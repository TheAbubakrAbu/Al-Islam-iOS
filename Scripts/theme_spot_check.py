#!/usr/bin/env python3
"""Write the two pages a person reads to check what Ask AI says (Docs/Product):

    Ask AI Theme Spot Check.md       the subjects people argue over, in the app's exact words. Everything above
                                     the line "<!-- made by theme_spot_check.py -->" is written by hand and kept.
    Ask AI Scholars' Sentences.md    every sentence that gives a view of scholars, for a qualified reader, with the
                                     IslamQA answer it follows.

    python3 Scripts/theme_spot_check.py

Run it after a change to Scripts/theme_atlas.
"""

import glob
import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent
sys.path.insert(0, str(ROOT))
from build_theme_answers import marked  # noqa: E402

DOCS = ROOT.parent / "Docs" / "Product"
PAGE = DOCS / "Ask AI Theme Spot Check.md"
SCHOLARS = DOCS / "Ask AI Scholars' Sentences.md"
LINE = "<!-- made by theme_spot_check.py -->"
FIRST = """striking-and-discord cruelty-in-marriage self-harm-and-despair music-and-singing hijab aishah apostasy jihad
rules-of-war jizyah-and-protected-peoples non-muslims allegiance-and-disavowal slaves-and-freeing prescribed-punishments zina
people-of-lut polygyny inheritance women-in-islam abortion-and-the-unborn marrying-non-muslims guardian-and-consent-in-marriage mawlid tawassul
visiting-graves magic-and-evil-eye images-and-statues riba imitating-others-and-festivals fitrah childlessness
battle-of-the-trench divorce contraception khawarij rape-and-assault""".split()


def main():
    themes = [t for f in sorted(glob.glob(str(ROOT / "theme_atlas" / "*.json"))) for t in json.load(open(f, encoding="utf-8"))]
    written = {t["id"]: t for f in glob.glob(str(ROOT / "theme_atlas" / "sentences" / "*.json")) for t in json.load(open(f, encoding="utf-8"))}
    pages = json.loads((ROOT / "theme_atlas" / "checks" / "islamqa.json").read_text(encoding="utf-8"))
    by_id = {t["id"]: t for t in themes}
    missing = [i for i in FIRST if i not in by_id]
    if missing:
        sys.exit(f"no such theme: {missing}")

    def link(page):
        arabic, number = page.startswith("ar/"), page.removeprefix("ar/")
        place = number if "/" in number else "answers/" + number
        return f"[IslamQA {number}](https://islamqa.info/{'ar' if arabic else 'en'}/{place})"

    def lines(sentences):
        def behind(s):
            return ", ".join(s["refs"] + [link(p) for p in s.get("src", [])[:1]])
        return " ".join(marked(s["t"]) + (f" ({behind(s)})" if behind(s) else "") for s in sentences)

    out = [PAGE.read_text(encoding="utf-8").split(LINE)[0].rstrip(), "", LINE, ""]
    for number, key in enumerate(FIRST, 1):
        theme, words = by_id[key], written[key]
        out += [f"## {number}. {theme['title']}", "", lines(words["opening"]), ""]
        for section in words["sections"]:
            out += [f"**{section['label']}.** {lines(section['say'])}", ""]
    PAGE.write_text("\n".join(out).rstrip() + "\n", encoding="utf-8")

    said = {}
    for theme in themes:
        words = written[theme["id"]]
        for label, sentences in [("the opening", words["opening"])] + [(s["label"], s["say"]) for s in words["sections"]]:
            for place, sentence in enumerate(sentences):
                if sentence.get("src"):
                    before = sentences[place - 1]["t"] if place else ""
                    said.setdefault(sentence["t"], (sentence, []))[1].append((theme["title"], label, before))
    stronger = sum("stronger view" in text for text in said)
    out = ["# Ask AI: the views of scholars it gives, and where each comes from", "",
           f"{len(said)} sentences that give a view of scholars, not only what a verse or narration says. {stronger} of them take a side",
           "(\"the stronger view\"). Each follows an answer on IslamQA (islamqa.info), named under it, and was checked against that answer",
           "by a second reader. Both readers were AI. No scholar has read these. If someone qualified can read one page of the",
           "app's answers, this is the page: does the answer say this, and is it told fairly?", "",
           "Under each: the subject and section it stands in, the sentence before it, and its sources.", ""]
    for number, (text, (sentence, places)) in enumerate(said.items(), 1):
        title, label, before = places[0]
        more = f" (and {len(places) - 1} more)" if len(places) > 1 else ""
        sources = "; ".join([f"{link(p)}, {pages[p]}" for p in sentence["src"]] + sentence["refs"])
        out += [f"{number}. **{marked(text)}**", f"   {title}, {label}{more}." + (f" After: \u201c{marked(before)}\u201d" if before else ""),
                f"   Sources: {sources}"]
    SCHOLARS.write_text("\n".join(out) + "\n", encoding="utf-8")
    print(f"{len(FIRST)} subjects, {len(said)} views of scholars, {stronger} of them \"the stronger view\"")


if __name__ == "__main__":
    main()
