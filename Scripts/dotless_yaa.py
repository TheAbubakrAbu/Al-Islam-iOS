"""A yaa typed without its dots (رَضِىَ, شَىْءٍ, أَبِى), read as the yaa it is: `HadithFold.dottingYaas` in Python.

Several hadith books type ى for ي, and the search fold makes a ى an alif (for هُدَى). The scripts that fold hadith text the
way the app does put it through `dotting` first. The rule and its exceptions are explained at the Swift function
(iPhone/Hadith/Models/HadithFold.swift); `python3 Scripts/refold_hadith_packs.py --check` holds the packs to that one, and
build_hadith_search_parts.py holds this one to the packs.
"""
import re

_VOWEL = "\u064b-\u0652"
_QURANIC = "\u06d6-\u06ed\u08f0-\u08f2\u0656\u0657\u065e"
_MARK = "\u064b-\u065f\u0670\u06d6-\u06ed\u08f0-\u08f2"
_YAA = re.compile(f"([\u0621-\u064a]?)([{_MARK}\u0640]*)\u0649([{_VOWEL}]*)(?![{_MARK}])(?=(.?))", re.S)
_FATHATAN, _FATHA, _KASRA, _SHADDAH = "\u064b\u064e\u0650\u0651"


def _is_yaa(letter, before, own, following):
    if re.search(f"[\u0670{_QURANIC}]", before):
        return False
    if not own.strip(_FATHATAN):
        return _KASRA in before or (not own and following == "\u0621")
    if letter in ("", "\u0627", "\u0640") or _FATHA not in before:
        return True
    if _SHADDAH in own:
        return letter != "\u062a" or _SHADDAH not in before
    return _FATHA not in own and not (_KASRA in own and letter == "\u064a")


def dotting(text):
    """`text` with every ى that is certainly a yaa written ي, one character for one."""
    if "\u0649" not in text:
        return text
    return _YAA.sub(lambda m: m[1] + m[2] + ("\u064a" if _is_yaa(m[1], m[2], m[3], m[4]) else "\u0649") + m[3], text)
