#!/usr/bin/env python3
"""Three spellings of the riwayah texts that draw or compare wrongly, put right in place.

    python3 Scripts/patch_riwayah_marks.py            # patch, rebuild, verify
    python3 Scripts/patch_riwayah_marks.py --check    # fail unless every text is right

  1. THE ALIF WITH A MADD AS ONE CHARACTER. The Quran's texts write it as the alif and then its madd sign
     (U+0627 U+0653), 3,000 times and more. 13 words had the modern letter آ (U+0622), which the mushaf does not
     use: إِسۡرَآ۟يلَ 7:136, لَآ 37:25, جّٜآءَتۡ 7:43, خَآئِفِينَ 2:113, ءَآلذَّكَرَيۡنِ 6:144 and their like. It draws the same and
     searches the same, but it is another word to anything that compares letters (Exact Letters, the list of a
     word's other places).
  2. A STOP SIGN BEFORE THE LETTER'S OWN MARKS. 21 words of Warsh and one of Qaloon type the stop sign (U+06D6 to
     U+06DB) before the vowel, the tanween, the small waaw or yaa, the sukoon or the madd of the same letter
     (كُلِّهِۦۖ 3:119), and in 12 of them every face then draws the marks in each other's place. The stop sign goes
     after them, as in the other 4,000. The prostration sign (U+06E9) is no mark of the letter and stays last.
  3. A VOWEL BEFORE ITS SHADDAH. 80 words of the twelve newer texts type the vowel or the tanween first (نُزِّلَ 4:136).
     Every face draws both orders the same, but they are two different words to anything that compares letters. The
     shaddah goes first, as in the Quran's other texts.

No letter, vowel or reading changes: only how the same signs are typed. Every other odd order was drawn in both
orders on 2026-12-24 and comes out the same, so it is left. What is rewritten is what patch_riwayah_sukoon.py
rewrites: the twelve deflates (then qiraah.solidpack), the seven sources in the engine checkout and qiraat.qpk.
"""
from __future__ import annotations

import pathlib
import re
import sys

HERE = pathlib.Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import build_solidpacks  # noqa: E402
import patch_riwayah_sukoon as sukoon_pass  # noqa: E402
from sukoon import RIWAYAH_TEXTS  # noqa: E402

STOPS = set(map(chr, range(0x06D6, 0x06DC)))
VOWEL_THEN_SHADDAH = re.compile("([\u064B-\u0650\u0656\u0657\u065E])\u0651")


def is_letter(c: str) -> bool:
    return "\u0621" <= c <= "\u064A" and c != "\u0640" or c == "\u0671"


def normalize_marks(word: str) -> str:
    word = VOWEL_THEN_SHADDAH.sub("\u0651\\1", word.replace("\u0622", "\u0627\u0653"))
    out, held = [], []
    for c in word:
        if is_letter(c) or c == "\u06E9":
            out += held
            held = []
        if c in STOPS:
            held.append(c)
        else:
            out.append(c)
    return "".join(out + held)


def main() -> None:
    check = "--check" in sys.argv
    sukoon_pass.normalize_sukoon = normalize_marks  # its walk of the texts and the pack, with this rule
    total = 0
    for path in RIWAYAH_TEXTS(sukoon_pass.ROOT):
        for where, word, fixed in sukoon_pass.patch_text(path, check):
            print(f"  {path.name:34} {where:8} {word} -> {fixed}")
            total += 1
    for where, word, fixed in sukoon_pass.rebuild_qpk(check):
        print(f"  {'qiraat.qpk':34} {where:14} {word} -> {fixed}")
        total += 1
    if check:
        if total:
            raise SystemExit(f"ERROR: {total} words to put right; run Scripts/patch_riwayah_marks.py")
        print("every riwayah text is typed the one way")
        return
    print(f"{total} words changed")
    if total:
        build_solidpacks.build("qiraah.solidpack", build_solidpacks.FAMILIES["qiraah.solidpack"])
    sukoon_pass.check_qpk_against_json()


if __name__ == "__main__":
    main()
