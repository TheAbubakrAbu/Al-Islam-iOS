#!/usr/bin/env python3
"""Check the written sentences of the Theme Atlas (Scripts/theme_atlas/sentences/*.json) against the packs.

    python3 Scripts/check_theme_sentences.py [file.json ...]

They are what Ask AI answers a theme's question with, instead of the on-device model's own words
(Docs/Product/Ask AI Themes Plan.md, section 11); Scripts/build_theme_answers.py packs them for the app.

Each theme has an `opening` and, for every section, `say` (its sentences) and `words` (each passage's own
key words). A sentence is {"t": text, "refs": [passages]}: the numbers it carries in the answer.

How they are written (each rule is here because a first draft broke it):
- Every claim of a sentence is found in a passage it names, and it names no passage that does not carry one.
- Where scholars differ the app follows the view of IslamQA (islamqa.info), with its evidence from the Quran and the
  authentic Sunnah (Abu, 2026-12-23): "The stronger view is that ..., because the Prophet said ...". Where most scholars
  hold something else the same sentence says so. Never "consensus". "Scholars differ" stands only where IslamQA leaves it open.
- What no passage says by itself (such a view, who may carry out a punishment, how a hard narration is understood) is a
  sentence of its own that starts with one of STARTS and names in `src` the IslamQA answer that sets it out, by its
  number ("249") or its path ("articles/60"), best first. The title of each stands in Scripts/theme_atlas/checks/islamqa.json;
  only a page that was opened and read is listed there. The app links to the first.
- Hard words stay: the part of a verse or narration a critic quotes is said plainly, with its limit, and the
  key words are never cut before a "not", an "except", an "if" or the half that hurts.
- Speaker, conditions and limits stay with the thing they belong to. Punishments are for a court and ruler.
  Nothing about a home or a marriage can be read as leave to hurt anyone.
- Plain spelling (Quran, Aishah, zakat): the app's marks are added by Scripts/transliteration_marks.py.

The order of work: one writer, then a fact-checker who has not seen the drafts being written, then a third
reader who opens every passage and ties each sentence to the ones that carry it. On the sample the second
found 73 things in 218 sections (6 serious) and the third 17 more: no step can be left out.
"""
import glob, json, re, sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent
sys.path.insert(0, str(ROOT))
import askai_atlas as atlas  # noqa: E402
import askai_packs as packs  # noqa: E402

STARTS = ("Scholars", "Most scholars", "The four schools", "The stronger view")
SCHOLARS = re.compile("(" + "|".join(STARTS) + r")\b")
PAGES = json.loads((ROOT / "theme_atlas/checks/islamqa.json").read_text(encoding="utf-8"))
library = packs.Library()
themes = {t["id"]: t for f in glob.glob(str(ROOT / "theme_atlas/*.json")) for t in json.loads(Path(f).read_text(encoding="utf-8"))}


def passage_text(reference):
    kind, item, _ = library.passage(reference)
    whole = library.verses[reference]["saheeh"] if kind == "verse" else f"{item.narrator or ''} {item.english or ''}"
    return " ".join(whole.split())


def check(path):
    problems, sentences = [], 0
    for theme in json.loads(Path(path).read_text(encoding="utf-8")):
        name = theme["id"]
        if name not in themes:
            problems.append(f"{name}: no such theme")
            continue
        facets = themes[name]["facets"]
        if len(facets) != len(theme["sections"]):
            problems.append(f"{name}: {len(facets)} sections in the theme, {len(theme['sections'])} here")
            continue
        parts = [("opening", theme["opening"], {r for f in facets for r in f["key"]}, 8, 48)]
        for facet, section in zip(facets, theme["sections"]):
            if atlas.unmarked(facet["label"]) != atlas.unmarked(section["label"]):
                problems.append(f"{name}: section \"{section['label']}\" is \"{facet['label']}\" in the theme")
            parts.append((section["label"], section["say"], set(facet["key"]), 10, 64))
            for reference in facet["key"]:
                words = section["words"].get(reference)
                if not words:
                    problems.append(f"{name} / {section['label']}: no key words for {reference}")
                elif " ".join(words.split()) not in passage_text(reference):
                    problems.append(f"{name} / {section['label']}: not {reference}'s own words: {words[:70]}")
                elif not 3 <= len(words.split()) <= 44 and " ".join(words.split()) != passage_text(reference):
                    problems.append(f"{name} / {section['label']}: {reference}: {len(words.split())} key words")
            for reference in set(section["words"]) - set(facet["key"]):
                problems.append(f"{name} / {section['label']}: key words for {reference}, which is not in the section")
        for label, lines, allowed, least, most in parts:
            where = f"{name} / {label}"
            count = sum(len(line["t"].split()) for line in lines)
            if not least <= count <= most:
                problems.append(f"{where}: {count} words")
            if not any(line["refs"] for line in lines):
                problems.append(f"{where}: no sentence rests on a passage")
            if re.match(r"(Yes|No)\b[:,.]", lines[0]["t"]):
                problems.append(f"{where}: opens with a yes or a no, under a heading that asks nothing")
            for line in lines:
                sentences += 1
                if not line["refs"] and not SCHOLARS.match(line["t"]):
                    problems.append(f"{where}: no passage for: {line['t'][:70]}")
                if (SCHOLARS.match(line["t"]) or not line["refs"]) and not line.get("src"):
                    problems.append(f"{where}: a view without its source: {line['t'][:70]}")
                for page in line.get("src", []):
                    if page not in PAGES:
                        problems.append(f"{where}: IslamQA {page} is not in islamqa.json")
                for reference in line["refs"]:
                    if reference not in allowed:
                        problems.append(f"{where}: {reference} is not a passage here")
                if re.search("\u2014| - |!|\\bconsensus\\b", line["t"]):
                    problems.append(f"{where}: a dash, an exclamation mark or \"consensus\": {line['t'][:70]}")
    return problems, sentences


if __name__ == "__main__":
    total = 0
    failed = []
    for path in sys.argv[1:] or sorted(glob.glob(str(ROOT / "theme_atlas/sentences/*.json"))):
        problems, sentences = check(path)
        total += sentences
        failed += problems
    print("\n".join(failed + [f"{total} sentences, {len(failed)} problems"]))
    sys.exit(1 if failed else 0)
