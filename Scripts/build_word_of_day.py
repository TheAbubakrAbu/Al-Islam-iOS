#!/usr/bin/env python3
"""Build Resources/Data/Quran/WordOfDay.json.xz - the Word of the Day corpus.

    ./Scripts/build_word_of_day.py [/path/to/Tilawa]            build the pack
    ./Scripts/build_word_of_day.py --report [/path/to/Tilawa]   build it and print every word's count
    ./Scripts/build_word_of_day.py --check [/path/to/Tilawa]    rebuild in memory, fail if the pack differs

Tilawa (Jamil Hammoudeh, with permission) curates the first 149 pieces of Quranic vocabulary in
src/data/generated/wordOfDay.ts. This script takes from it their ORDER and each word's anchor (the exact
KFGQPC token of an occurrence, the form the card shows). The 151 after them (2026-12-01, wod-150 on) were
chosen for this app, themes interleaved so consecutive days feel varied, and carry their anchor in
Scripts/word_of_day_words.tsv itself. Every word's transliteration and meaning come from that file,
reviewed by hand, and everything else is derived here.

THE REVIEWED FILE
-----------------
A Tilawa word is one row of three columns, id, transliteration, meaning (its anchor is Tilawa's). An
app word is five: id, the anchor token as written, its place "surah:ayah:token" (1-based whitespace
tokens of this app's Hafs text, Tilawa's convention), transliteration, meaning. The written token is a
check: the build stops when it is not the token at that place. Rows come in the order the days walk.

WHAT COUNTS AS THE WORD
-----------------------
Every Quran word whose stem is the anchor's dictionary word (its lemma) in the same number and gender,
for a verb the same tense and person, whatever is attached to it: a conjunction or preposition in front
(و ف ب ل ك), the article, a pronoun ending, any case ending. So ٱلۡمِيزَانَ counts وَٱلۡمِيزَانَ and
بِٱلۡمِيزَانِ too: 9, not the 3 of its exact spelling. Its plural مَوَٰزِين is not counted (the card's
Form row has every form of the lemma, its Root row the whole root). It is the unit behind the Quran's
well known counts: ٱلدُّنۡيَا and ٱلۡأٓخِرَة 115 each.

Spelling alone could not do this (until 2026-12-01 the count was of the exact written form, folded): it
missed the word whenever a particle was joined to it, and it MERGED different words written with the
same letters, ٱلذَّكَر "the male" with ٱلذِّكۡر "the reminder", ٱلۡبِرّ "righteousness" with ٱلۡبَرّ
"the land".

The morphology is the Quranic Arabic Corpus file Scripts/build_quran_vocabulary.py pins (commit +
SHA-256). Its number and gender tags slip now and then (قِيَٰمَة once tagged plural, ذُرِّيَّة once
masculine), so a word of the same lemma written exactly like one in the anchor's own number and gender
counts as well.

Occurrences are located in THIS app's Hafs text (Quran-Tajweed-Engine/sources/Quran.json) as 0-based
whitespace-token indices, the ones the reader tints. Corpus words line up one to one with the text's
letter tokens in all but seven ayahs, where the two split بَعۡدَ مَا and the like differently; those are
matched by their letters.

Pack layout (version 2): {"version": 2, "words": [{"id", "tr", "en", "s", "a", "p", "n",
"occ": [[surah, ayah, [token, ...]], ...]}]} - `s`:`a` token `p` is the anchor, `n` the count, `occ`
every ayah in mushaf order (its first is where the word first appears). The written form is NOT
stored: it is the app's own token at the anchor, read from the Quran text at runtime.
"""
import json, lzma, pathlib, re, subprocess, sys
from collections import Counter, defaultdict

ROOT = pathlib.Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "Scripts"))
import build_quran_vocabulary as vocab  # noqa: E402  (the pinned corpus download)

QURAN_JSON = ROOT.parent / "Quran-Tajweed-Engine" / "sources" / "Quran.json"
WORDS_TSV = ROOT / "Scripts" / "word_of_day_words.tsv"
OUT = ROOT / "Resources" / "Data" / "Quran" / "WordOfDay.json.xz"

_MARKS = re.compile("[ً-ٟۖ-ۭـ]")
_LETTER = re.compile(r"[ء-غف-يٱ-ۓۺ-ۿ]")

# Gender and number as the corpus tags a noun; a verb keeps its person tag whole (3MP, 2MS ...).
_GENDER_NUMBER = {"M": "MS", "MS": "MS", "F": "FS", "FS": "FS", "MD": "MD", "FD": "FD",
                  "MP": "MP", "FP": "FP", "P": "P", "D": "D", "S": "S"}
_PERSON = re.compile(r"[123](MS|FS|MD|FD|MP|FP|M|F|D|P|S)?")


def fold(token: str) -> str:
    """Harakat and annotation marks off, alif wasla and the hamza carriers on their base letter. The
    dagger alif is KEPT (Tilawa's fold), so genuinely different forms never merge."""
    return (_MARKS.sub("", token)
            .replace("ٱ", "ا")
            .replace("أ", "ا").replace("إ", "ا")
            .replace("ؤ", "و")
            .replace("ئ", "ي"))


def letters(text: str) -> int:
    return len(_LETTER.findall(fold(text)))


def xz(body: bytes) -> bytes:
    dict_size = 1 << 16
    while dict_size < len(body) and dict_size < (1 << 26):
        dict_size <<= 1
    filters = [{"id": lzma.FILTER_LZMA2, "preset": 9 | lzma.PRESET_EXTREME, "dict_size": dict_size}]
    return lzma.compress(body, format=lzma.FORMAT_XZ, check=lzma.CHECK_CRC32, filters=filters)


def tilawa_words(tilawa: pathlib.Path) -> list[dict]:
    """The generated TS array, evaluated by node (it is a plain object literal after the types go)."""
    source = tilawa / "src" / "data" / "generated" / "wordOfDay.ts"
    if not source.exists():
        raise SystemExit(f"source not found: {source}")
    script = (
        "const fs=require('fs');let t=fs.readFileSync(process.argv[1],'utf8');"
        "t=t.replace(/export type[\\s\\S]*?\\n};\\n/,'').replace(/^export /mg,'')"
        ".replace(/const WORDS_OF_DAY: [^=]*=/,'const WORDS_OF_DAY =');"
        "eval(t+';process.stdout.write(JSON.stringify(WORDS_OF_DAY))');"
    )
    raw = subprocess.run(["node", "-e", script, str(source)], check=True, capture_output=True).stdout
    return json.loads(raw)


def reviewed_rows() -> tuple[dict[str, tuple[str, str]], set[str], list[dict]]:
    """Every row's (transliteration, meaning) by id; the ids that are Tilawa's (three columns); and the
    app's own words (five columns) as entries shaped like Tilawa's, in file order."""
    rows: dict[str, tuple[str, str]] = {}
    tilawa_ids: set[str] = set()
    own: list[dict] = []
    for number, line in enumerate(WORDS_TSV.read_text(encoding="utf-8").splitlines(), 1):
        if not line.strip() or line.startswith("#"):
            continue
        parts = [p.strip() for p in line.split("\t")]
        if len(parts) not in (3, 5) or not all(parts):
            raise SystemExit(f"{WORDS_TSV.name}:{number}: expected id<TAB>transliteration<TAB>meaning, or "
                             "id<TAB>arabic<TAB>surah:ayah:token<TAB>transliteration<TAB>meaning")
        key, tr, en = parts[0], parts[-2], parts[-1]
        if key in rows:
            raise SystemExit(f"{WORDS_TSV.name}:{number}: {key} listed twice")
        if "\u2014" in line:
            raise SystemExit(f"{WORDS_TSV.name}:{number}: no em dashes")
        rows[key] = (tr, en)
        if len(parts) == 3:
            tilawa_ids.add(key)
            continue
        place = re.fullmatch(r"(\d+):(\d+):(\d+)", parts[2])
        if not place:
            raise SystemExit(f"{WORDS_TSV.name}:{number}: anchor {parts[2]!r} is not surah:ayah:token")
        own.append({"id": key, "arabic": parts[1], "surahId": int(place[1]), "ayahNumber": int(place[2]),
                    "wordPosition": int(place[3])})
    return rows, tilawa_ids, own


# MARK: - Morphology

class Word:
    """One corpus word, by its stems: their lemma, kind, gender/number (person for a verb) and spelling."""
    __slots__ = ("lemma", "kind", "category", "spelling")

    def __init__(self, segments: list):
        stems = [s for s in segments if not s.affix]
        self.lemma = tuple(s.lemma for s in stems)
        self.kind = tuple(next((t for t in ("PERF", "IMPF", "IMPV") if t in s.features), "N") for s in stems)
        self.category = tuple(next((_GENDER_NUMBER.get(t, t) for t in s.features
                                    if t in _GENDER_NUMBER or _PERSON.fullmatch(t)), "")
                              for s in stems)
        # The stem as written, marks off. A ta marbuta written open before a pronoun (ذُرِّيَّتِي) and the
        # alif of an accusative tanween (نَارًا) do not make it another word.
        spelled = fold("".join(s.form for s in stems))
        if any("SUFF" in s.features for s in segments):
            spelled = re.sub("ت$", "ة", spelled)
        if any("INDEF" in s.features for s in stems):
            spelled = re.sub("ا$", "", spelled)
        self.spelling = spelled

    @property
    def is_verb(self) -> bool:
        return any(k != "N" for k in self.kind)


def align(tokens: dict, corpus: dict) -> dict[tuple[int, int, int], tuple[int, int, int]]:
    """Corpus word (surah, ayah, word) -> app token (surah, ayah, index). One to one where the ayah's
    letter tokens and corpus words agree in number; elsewhere each corpus word goes to the token holding
    its first letter (the stream of letters is the same on both sides, checked)."""
    words_per_ayah = Counter((s, a) for (s, a, _w) in corpus)
    out = {}
    for key, raw in tokens.items():
        letter_tokens = [i for i, t in enumerate(raw) if _LETTER.search(t)]
        count = words_per_ayah[key]
        if len(letter_tokens) == count:
            for w, index in enumerate(letter_tokens, 1):
                out[(key[0], key[1], w)] = (key[0], key[1], index)
            continue
        starts, offset = [], 0
        for i in letter_tokens:
            starts.append((offset, i))
            offset += letters(raw[i])
        total, offset = offset, 0
        for w in range(1, count + 1):
            index = max(i for start, i in starts if start <= offset)
            out[(key[0], key[1], w)] = (key[0], key[1], index)
            offset += letters("".join(s.form for s in corpus[(key[0], key[1], w)]))
        if offset != total:
            raise SystemExit(f"{key[0]}:{key[1]}: the corpus and the text disagree on its letters; align it by hand")
    return out


def build(tilawa: pathlib.Path) -> tuple[bytes, list[str]]:
    quran = json.loads(QURAN_JSON.read_text(encoding="utf-8"))
    tokens, order = {}, []
    for surah in quran:
        for ayah in surah["ayahs"]:
            key = (int(surah["id"]), int(ayah["id"]))
            order.append(key)
            tokens[key] = ayah["textArabic"].split()

    corpus = vocab.load_corpus()
    token_of = align(tokens, corpus)
    corpus_at = {}
    for location in sorted(token_of):
        corpus_at.setdefault(token_of[location], location)
    words = {location: Word(segments) for location, segments in corpus.items()}
    family: dict[tuple, list] = defaultdict(list)
    for location in sorted(words):
        word = words[location]
        if any(word.lemma):
            family[(word.lemma, word.kind)].append(location)

    reviewed, tilawa_ids, own = reviewed_rows()
    entries = tilawa_words(tilawa)
    missing = [e["id"] for e in entries if e["id"] not in tilawa_ids]
    if missing:
        raise SystemExit(f"{WORDS_TSV.name} has no three-column row for {', '.join(missing)}")
    stray = sorted(tilawa_ids - {e["id"] for e in entries})
    if stray:
        raise SystemExit(f"{WORDS_TSV.name} lists ids Tilawa does not: {', '.join(stray)}")
    taken = sorted({e["id"] for e in entries} & {e["id"] for e in own})
    if taken:
        raise SystemExit(f"{WORDS_TSV.name}: {', '.join(taken)} are Tilawa's ids; give the app's word another")
    entries = entries + own

    out, report, seen = [], [], set()
    for entry in entries:
        s, a, p = int(entry["surahId"]), int(entry["ayahNumber"]), int(entry["wordPosition"]) - 1
        anchor_tokens = tokens.get((s, a))
        if anchor_tokens is None or p >= len(anchor_tokens):
            raise SystemExit(f"{entry['id']}: anchor {s}:{a} word {p + 1} is outside this app's text")
        if fold(anchor_tokens[p]) != fold(entry["arabic"]):
            raise SystemExit(f"{entry['id']}: anchor token differs: app {anchor_tokens[p]!r} vs listed {entry['arabic']!r}")
        location = corpus_at.get((s, a, p))
        if location is None:
            raise SystemExit(f"{entry['id']}: no corpus word at {s}:{a} token {p}")
        anchor = words[location]
        if not any(anchor.lemma):
            raise SystemExit(f"{entry['id']}: the corpus gives {anchor_tokens[p]} no dictionary form")
        identity = (anchor.lemma, anchor.kind, anchor.category)
        if identity in seen:
            raise SystemExit(f"{entry['id']}: the same word as an earlier entry")
        seen.add(identity)

        relatives = family[(anchor.lemma, anchor.kind)]
        if anchor.is_verb:
            same = [l for l in relatives if words[l].category == anchor.category]
        else:
            spellings = {words[l].spelling for l in relatives if words[l].category == anchor.category}
            same = [l for l in relatives
                    if words[l].category == anchor.category or words[l].spelling in spellings]
        hits: dict[tuple[int, int], set[int]] = defaultdict(set)
        for l in same:
            ts, ta, ti = token_of[l]
            hits[(ts, ta)].add(ti)
        if p not in hits.get((s, a), set()):
            raise SystemExit(f"{entry['id']}: the anchor is not among its own occurrences")
        occ = [[key[0], key[1], sorted(hits[key])] for key in order if key in hits]

        tr, en = reviewed[entry["id"]]
        out.append({"id": entry["id"], "tr": tr, "en": en, "s": s, "a": a, "p": p, "n": len(same), "occ": occ})
        report.append(f"{entry['id']}\t{anchor_tokens[p]}\t{en}\t{len(same)}\tfirst {occ[0][0]}:{occ[0][1]}")

    pack = {"version": 2,
            "source": "Tilawa wordOfDay.ts (the first 149 words and their anchors), the rest chosen for this "
                      "app; transliteration and meaning reviewed in Scripts/word_of_day_words.tsv; occurrences "
                      "by lemma, number and gender from the Quranic Arabic Corpus, located in this app's Hafs text",
            "words": out}
    body = json.dumps(pack, ensure_ascii=False, separators=(",", ":")).encode("utf-8")
    return body, report


def main() -> None:
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    tilawa = pathlib.Path(args[0]) if args else ROOT.parent / "Tilawa"
    body, report = build(tilawa)
    if "--check" in sys.argv:
        if lzma.decompress(OUT.read_bytes()) != body:
            raise SystemExit(f"{OUT.name} is stale: rerun ./Scripts/build_word_of_day.py")
        print(f"{OUT.name} matches ({len(report)} words)")
        return
    if "--report" in sys.argv:
        print("\n".join(report))
    OUT.parent.mkdir(parents=True, exist_ok=True)
    OUT.write_bytes(xz(body))
    words = json.loads(body)["words"]
    print(f"{len(words)} words, {sum(w['n'] for w in words)} occurrences, {len(body):,} B json -> {OUT.stat().st_size:,} B xz")


if __name__ == "__main__":
    main()
