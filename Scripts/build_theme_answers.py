#!/usr/bin/env python3
"""Build Resources/Data/Islam/ThemeAnswers.xz: the written sentences of every hand-written theme.

    build_theme_answers.py [--check] [--partial]

Ask AI answers a question about a theme in these words and no others: the theme's opening, each
section's sentences with the passages they rest on, and each passage's own key words. They are written
and checked ahead of time (Scripts/theme_atlas/sentences/*.json, the rules in
Scripts/check_theme_sentences.py), because the on-device model finds the right passages and then explains them wrongly.

The file is lines of text, so the app reads one theme and leaves the rest alone (ThemeAnswerText.swift):

    {"version": 2, "books": [slug, ...]}
    theme-id <tab> {"p": [passage codes], "o": [[sentence, [places in p]], ...],
                    "s": [[[[sentence, [places]], ...], [[place, key words], ...]], ...]}

A sentence that gives a view or an explanation of scholars has a third part, the IslamQA answer that sets it out ("249"):
the app links to it. Two kinds have none, though the source stands in the JSON: the lines that keep punishment and fighting
from private people or speak to someone who was harmed (GUARD: the page is about something harsher than the line), and every
theme in GENTLE. A page that is only in Arabic ("ar/148347") is not linked either.

A verse is surah * 1000 + ayah; a narration is minus (book * 100000 + row) minus one, as in the Theme Atlas.
Sections stand in the theme's own order. The app's marks (ṣ, ḥ, ā, ʿ) are put on the sentences here, never
in the sources and never on a passage's own words.

`--check` compares with the shipped file without writing (exit 1 when they differ). `--partial` builds although themes are
still unwritten (the app answers those with the model). Rebuild after a change to the sentences, to
Scripts/theme_atlas or to a hadith pack.
"""

import json
import lzma
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent
sys.path.insert(0, str(ROOT))
import askai_packs as packs  # noqa: E402
import check_theme_sentences as checker  # noqa: E402
import transliteration_marks as marks  # noqa: E402
from build_theme_atlas import xz_compress  # noqa: E402

OUT = packs.DATA / "Islam" / "ThemeAnswers.xz"
BOOKS = list(packs.THEME_BOOKS)
GUARD = re.compile(r"\b(rulers?|courts?|judges?|private (people|person|revenge)|harmed|wronged|attacked|abused|forced)\b")
# Opened by someone who may be in danger, in despair or losing their faith: a fatwa page on marriage, patience or the
# penalty for leaving Islam is no help to them.
GENTLE = {t["id"] for t in checker.themes.values() if t.get("alone")} | {"striking-and-discord", "apostasy"}
# Names the marks table takes for another word.
NAMES = {
    "Abī Ṣarḥ": "Abī Sarḥ",
    "bin Amīr": "bin ʿĀmir", "ibn Amīr": "ibn ʿĀmir",
    "told Ḥākim": "told Ḥakīm", "Ḥākim ibn": "Ḥakīm ibn",
    "At Al-Bāqī,": "At al-Baqīʿ,", "al-Bāqī,": "al-Baqīʿ,",
    "(hādī)": "(hady)",
    "hammām": "ḥammām",
    "one qirāʾāt": "one qīrāṭ", "two qirats": "two qīrāṭs",
    "Āsiyah (disobedient)": "ʿĀṣiyah (disobedient)",
    "called Hazn": "called Ḥazn",
    "Maqil": "Maʿqil",
    "Sad ibn": "Saʿd ibn", "Sad bin": "Saʿd bin", "told Sad ": "told Saʿd ", "Sad, a Companion": "Saʿd, a Companion",
    "when Ṣād reported": "when Saʿd reported",
    "Ḥajar and baby": "Hājar and baby", "when Ḥajar asked": "when Hājar asked",
    "Abū Huraira ": "Abū Hurayrah ", "bin Ubai ": "bin Ubayy ", "Ubai found": "Ubayy found", "Um Hāniʾ": "Umm Hāniʾ",
    "al-As bin Wail": "al-ʿĀṣ bin Wāʾil", "Abul-As": "Abul-ʿĀṣ", "for Amr's father": "for ʿAmr's father", "said so to Amr,": "said so to ʿAmr,",
    "Dhul Qaʿdah": "Dhul-Qaʿdah", "La ḥawla": "Lā ḥawla", "(tābiʿ)": "(tabīʿ)", "rakʿāts": "rakʿahs", "rūmiest": "roomiest",
    "Rubāʿī said": "Ar-Rubayyiʿ said",
}
# Names the marks table does not know.
WORDS = {
    "Bani": "Banī", "Hudhaifa": "Ḥudhayfah", "Awfa": "Awfā", "Afra": "ʿAfrāʾ", "Murara": "Murārah", "Hamnah": "Ḥamnah",
    "al-Tanim": "at-Tanʿīm", "Ruma": "Rūmah", "Furayah": "Furayʿah", "Subaiah": "Subayʿah", "Khansa": "Khansāʾ",
    "Judama": "Judāmah", "Uqba": "ʿUqbah", "Maiz": "Māʿiz", "Matta": "Mattā", "Fatima": "Fāṭimah", "Safiya": "Ṣafiyyah",
    "Anjasha": "Anjashah", "Arfajah": "ʿArfajah", "Wabisah": "Wābiṣah", "Lubaba": "Lubābah", "an-Naqi": "an-Naqīʿ",
    "Urwa": "ʿUrwah",
}
WORD = re.compile(r"(?<![\w-])(" + "|".join(map(re.escape, WORDS)) + r")(?![\w-])")


def marked(text):
    out = marks.mark(text)
    for wrong, right in NAMES.items():
        out = out.replace(wrong, right)
    return WORD.sub(lambda found: WORDS[found[1]], out)


def code(reference):
    kind, item, _ = checker.library.passage(reference)
    if kind == "verse":
        surah, ayah = reference.split(":")
        return int(surah) * 1000 + int(ayah)
    return -(BOOKS.index(item.slug) * 100_000 + item.row) - 1


def entry(theme, written):
    place, passages = {}, []

    def at(reference):
        if reference not in place:
            place[reference] = len(passages)
            passages.append(code(reference))
        return place[reference]

    def link(line):
        guards = not line["refs"] and GUARD.search(line["t"])
        english = [page for page in line.get("src", []) if not page.startswith("ar/")]
        return [] if guards or theme["id"] in GENTLE else english[:1]

    def lines(sentences):
        return [[marked(line["t"]), [at(r) for r in line["refs"]]] + link(line) for line in sentences]

    opening = lines(written["opening"])
    sections = [[lines(section["say"]), [[at(r), " ".join(section["words"][r].split())] for r in facet["key"]]]
                for facet, section in zip(theme["facets"], written["sections"])]
    return {"p": passages, "o": opening, "s": sections}


def main(argv):
    files = sorted((ROOT / "theme_atlas" / "sentences").glob("*.json"))
    problems = [line for path in files for line in checker.check(path)[0]]
    written = {t["id"]: t for path in files for t in json.loads(path.read_text(encoding="utf-8"))}
    missing = sorted(set(checker.themes) - set(written))
    if problems or (missing and "--partial" not in argv):
        print("\n".join(problems[:40]))
        print(f"{len(problems)} problems, {len(missing)} themes unwritten: {', '.join(missing[:12])}")
        return 1
    rows = [json.dumps({"version": 2, "books": BOOKS}, separators=(",", ":"))]
    for key in sorted(written):
        rows.append(key + "\t" + json.dumps(entry(checker.themes[key], written[key]), ensure_ascii=False, separators=(",", ":")))
    body = ("\n".join(rows) + "\n").encode("utf-8")
    if "--check" in argv:
        same = OUT.is_file() and lzma.decompress(OUT.read_bytes()) == body
        print(f"{OUT.name}: {'up to date' if same else 'OUT OF DATE (run Scripts/build_theme_answers.py)'}")
        return 0 if same else 1
    blob = xz_compress(body)
    OUT.write_bytes(blob)
    print(f"{OUT.name}: {len(written)} themes, {len(body):,} raw -> {len(blob):,} xz" + (f", {len(missing)} unwritten" if missing else ""))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
