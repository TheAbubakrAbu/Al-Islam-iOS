"""Counts the Quran's grammar for the Grammar in Numbers page
(iPhone/Islam/Arabic/GrammarCh8Quran.swift, `QuranGrammarCounts`).

Source: the Quranic Arabic Corpus morphology, revised edition (github.com/mustafa0x/quran-morphology,
quran-morphology.txt): one line per segment of each of the 77,429 words, its part of speech (N, V, P)
and its features. Not shipped with the app; fetch it once:

  curl -sSL -o /tmp/quran-morphology.txt \\
    https://raw.githubusercontent.com/mustafa0x/quran-morphology/master/quran-morphology.txt

Run:  python3 Scripts/count_quran_grammar.py /tmp/quran-morphology.txt   (prints the Swift table)

The cases, moods, tenses and voices the corpus has wrong are put right first, from
Scripts/word_grammar_corrections.tsv, the same rows the word card's grammar is built with.

What is counted (checked 2026-12-09 against a marhaba! reel: every figure matches, Forms I and IV
aside, which the reel counts with the four-letter verbs in them):
  nouns by case   stems tagged N with NOM/ACC/GEN, leaving out the adverbs of time and place (T, LOC),
                  the question and condition words (INTG, COND) and the verb-like nouns (NV)
  verbs           stems tagged V, by PERF (past), IMPF (present), IMPV (command)
  present moods   IMPF by MOOD:IND (raf'), MOOD:SUBJ (naSb), MOOD:JUS (jazm)
  verb forms      VF:n, Form I when none is given; a four-letter root's verbs apart ("four"), though
                  the corpus files them under I and IV (the reel's 12,323 for Form I is 12,309 + 14)
  maa             every segment whose lemma is ما, by its tag (REL, NEG, PREV, INTG, SUB, SUP, COND)
"""

import re
import sys
from collections import Counter, defaultdict
from pathlib import Path

CASES = ("NOM", "ACC", "GEN")
NOT_NOUNS = {"T", "LOC", "INTG", "COND", "NV"}
CORRECTIONS = Path(__file__).with_name("word_grammar_corrections.tsv")
ROMAN = ["I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX", "X", "XI", "XII"]


def letters(text: str) -> str:
    """A word's consonants, the same in both spellings."""
    return re.sub("[^\u0628-\u0647]", "", text)


def load_corrections(path: str) -> dict[tuple[str, str, str], set[str]]:
    """The right tags of each corrected word's stem, by the corpus's own word number: a few ayahs split their
    words differently there, so a word is found by its letters, next to where it stands in this app."""
    texts = defaultdict(lambda: defaultdict(str))
    for line in open(path, encoding="utf-8"):
        parts = line.split("\t")
        if len(parts) > 3 and parts[0][:1].isdigit():
            surah, ayah, word, _ = parts[0].split(":")
            texts[surah, ayah][int(word)] += parts[1]
    rows = {}
    for line in CORRECTIONS.read_text(encoding="utf-8").splitlines():
        if not line or line.startswith("#"):
            continue
        place, text, _, right = line.split("\t")
        surah, ayah, word = place.split(":")
        near = [n for n, other in texts[surah, ayah].items() if letters(other) == letters(text) and abs(n - int(word)) < 4]
        if not near:
            raise SystemExit(f"{place} {text}: not found in the corpus")
        stem = next(part for part in right.split(" + ") if part.split("|")[1].startswith("s"))
        rows[surah, ayah, str(min(near, key=lambda n: abs(n - int(word))))] = set(stem.split("=")[0].split("|"))
    return rows


def main(path: str) -> None:
    corrections = load_corrections(path)
    moved = Counter()
    words = set()
    cases = Counter()
    tenses = Counter()
    moods = Counter()
    forms = Counter()
    form_refs = defaultdict(list)
    maa = Counter()
    for line in open(path, encoding="utf-8"):
        parts = line.rstrip("\n").split("\t")
        if len(parts) < 4 or not parts[0][:1].isdigit():
            continue
        location, _, pos, features = parts
        surah, ayah, word, _ = location.split(":")
        words.add((surah, ayah, word))
        tags = features.split("|")
        if "LEM:ما" in tags:
            maa[tags[0]] += 1
        if "PREF" in tags or "SUFF" in tags:
            continue
        right = corrections.get((surah, ayah, word), set())
        if pos == "N" and "V" in right:
            pos, tags = "V", ["PERF", "VF:4"]  # 53:48, he made content: the corpus reads a noun
        if pos == "N" and tags[0] not in NOT_NOUNS:
            case = next((c for c in CASES if c in tags), None)
            right = next((c for c in CASES if c in corrections.get((surah, ayah, word), ())), case)
            if right != case:
                moved[f"{case} to {right}"] += 1
                case = right
            if case:
                cases[case] += 1
        elif pos == "V":
            tense = next(t for t in ("PERF", "IMPF", "IMPV") if t in tags)
            mood = next((t[5:] for t in tags if t.startswith("MOOD:")), "IND")
            if right := corrections.get((surah, ayah, word)):
                was = (tense, mood)
                tense = next(t for t in ("PERF", "IMPF", "IMPV") if t in right)
                mood = next((t[5:] for t in right if t.startswith("MOOD:")), "IND")
                if (tense, mood) != was:
                    moved[f"{' '.join(was)} to {tense} {mood}"] += 1
            tenses[tense] += 1
            if tense == "IMPF":
                moods[mood] += 1
            root = next((t[5:] for t in tags if t.startswith("ROOT:")), "")
            # A four-letter root has forms of its own (zalzala is its Form I, iTma'anna its Form IV);
            # the corpus numbers them with the three-letter forms, the page counts them apart.
            form = 0 if len(root) == 4 else next((int(t[3:]) for t in tags if t.startswith("VF:")), 1)
            forms[form] += 1
            if form == 9:
                form_refs[form].append(f"{surah}:{ayah}")

    verbs = sum(tenses.values())
    print(f"// put right first: {dict(moved)}", file=sys.stderr)
    print(f"    // Generated by Scripts/count_quran_grammar.py: {len(words)} words, {verbs} verbs")
    print(f"    static let words = {len(words)}")
    print(f"    static let nouns = (jarr: {cases['GEN']}, naSb: {cases['ACC']}, raf: {cases['NOM']})")
    print(f"    static let verbs = (past: {tenses['PERF']}, present: {tenses['IMPF']}, command: {tenses['IMPV']})")
    print(f"    static let moods = (raf: {moods['IND']}, naSb: {moods['SUBJ']}, jazm: {moods['JUS']})")
    print("    static let forms: [(form: String, count: Int)] = [")
    for form, count in sorted(forms.items(), key=lambda item: -item[1]):
        print(f'        ("{ROMAN[form - 1] if form else "four"}", {count}),')
    print("    ]")
    print(f"    // Form IX at: {', '.join(form_refs[9])}")
    names = {"REL": "relative", "NEG": "not", "PREV": "stopping", "INTG": "question",
             "SUB": "verbalNoun", "SUP": "extra", "COND": "condition"}
    print("    static let maa: [(job: Job, count: Int)] = [")
    for tag, count in maa.most_common():
        print(f"        (.{names.get(tag, tag)}, {count}),")
    print("    ]")


if __name__ == "__main__":
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    main(sys.argv[1])
