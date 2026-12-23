#!/usr/bin/env python3
"""Mark the words a reader SAYS in each Hisn al-Muslim entry that wraps its dua in a narration.

Abu, 2026-12-01: "For duas and dua of the day only include the dua part for all duas but if u wanna see
a source then click on it and it will show u full Hadith or Quran verse". About a fifth of the book's
268 entries give the dua inside the hadith that teaches it ("Allah's Messenger said: O Abdullah bin
Qais, should I not point you to one of the treasures of Paradise? ... Say: There is no might nor power
except with Allah"). The rows show only the dua; the citation opens the whole narration.

The words come from `Scripts/hisn_dua_words.json`, one entry per Hisn id:

  "hisn-260": {"arabic": ["<exact piece of the entry's arabic>", ...],
               "transliteration": ["<exact piece of the entry's transliteration>", ...],
               "translation": ["<exact piece of the entry's translation>", ...]}

`transliteration` may be left out only where the entry has none ("" or "--").

Every piece must be an EXACT substring of the pack's own text (nothing is retyped, so nothing can be
misquoted); several pieces are read in order and joined by an ellipsis. An entry with no words to say
(a narration about a virtue, a description of what the Prophet did) is listed as {"virtue": true} and
keeps its whole text. Entries not listed are their own dua already.

The pack gets `duaArabic` / `duaTransliteration` / `duaTranslation` on the listed entries (and loses them on any other), in
place. Run after Scripts/build_hisn_duas.py, which calls this at its end.

Usage: python3 Scripts/hisn_dua_words.py [--check]
"""
import json, lzma, os, sys

HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PACK = os.path.join(HERE, "Resources", "Data", "Islam", "HisnDuas.json.xz")
WORDS = os.path.join(HERE, "Scripts", "hisn_dua_words.json")
JOIN = " … "


def problems_for(entry, spec):
    out = []
    if spec.get("virtue"):
        if set(spec) - {"virtue", "why"}:
            out.append("a virtue entry carries words too")
        return out
    for field in ("arabic", "transliteration", "translation"):
        pieces = spec.get(field)
        if field == "transliteration" and pieces is None and entry[field].strip() in ("", "--"):
            continue
        if not isinstance(pieces, list) or not pieces:
            out.append(f"{field}: needs a list of one or more pieces")
            continue
        text = entry[field]
        at = 0
        for piece in pieces:
            if not isinstance(piece, str) or not piece.strip():
                out.append(f"{field}: empty piece")
                continue
            if piece != piece.strip():
                out.append(f"{field}: piece has outer spaces: {piece!r}")
            found = text.find(piece, at)
            if found < 0:
                where = "is not in the text" if piece not in text else "is out of order"
                out.append(f"{field}: piece {where}: {piece[:60]!r}")
                continue
            at = found + len(piece)
        joined = JOIN.join(pieces)
        # Only the Arabic must lose something: a transliteration or translation can already be the
        # dua alone where the Arabic still carries the narration.
        if field == "arabic" and len(joined) >= len(text):
            out.append(f"{field}: the excerpt is the whole text (leave the entry out)")
    return out


def main():
    check_only = "--check" in sys.argv
    root = json.loads(lzma.decompress(open(PACK, "rb").read()))
    words = json.load(open(WORDS, encoding="utf-8"))["entries"]
    by_id = {e["id"]: e for e in root["entries"]}
    if any("ḥ" in e["transliteration"] for e in root["entries"]):
        # The pieces are the book's own letters, so they are cut from a fresh pack (build_hisn_duas.py), and
        # transliteration_marks.py --packs marks the whole and the pieces alike afterwards.
        print("The pack has its marks already: run build_hisn_duas.py for a fresh one, then transliteration_marks.py --packs")
        sys.exit(0 if check_only else 1)
    problems = []
    for key, spec in words.items():
        if key not in by_id:
            problems.append(f"{key}: no such entry")
            continue
        problems += [f"{key}: {p}" for p in problems_for(by_id[key], spec)]
    if problems:
        print("\n".join(problems))
        print(f"{len(problems)} problems")
        sys.exit(1)
    excerpted = virtue = 0
    for entry in root["entries"]:
        entry.pop("duaArabic", None)
        entry.pop("duaTranslation", None)
        entry.pop("duaTransliteration", None)
        spec = words.get(entry["id"])
        if not spec or spec.get("virtue"):
            virtue += bool(spec)
            continue
        entry["duaArabic"] = JOIN.join(spec["arabic"])
        entry["duaTranslation"] = JOIN.join(spec["translation"])
        if spec.get("transliteration"):
            entry["duaTransliteration"] = JOIN.join(spec["transliteration"])
        excerpted += 1
    print(f"{excerpted} entries show their dua alone, {virtue} narrations of a virtue keep their text, "
          f"{len(root['entries']) - excerpted - virtue} are their own dua")
    if check_only:
        print("(checked only, pack unchanged)")
        return
    raw = json.dumps(root, ensure_ascii=False, separators=(",", ":")).encode("utf-8")
    with open(PACK, "wb") as f:
        f.write(lzma.compress(raw, preset=9))
    print(f"-> {PACK} ({os.path.getsize(PACK)} bytes)")


if __name__ == "__main__":
    main()
