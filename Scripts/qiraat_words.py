"""A word of the Quran as a reader says it, and what kind of difference stands between two of them.

`build_qiraat_word_counts.py` sets the app's twenty texts side by side with this. The prints do not all mark a word the
same way (the Maghribi ones write اِ۬ where Hafs's writes ٱ, leave the shaddah off ٱلذِينَ, set a dot for an eased
hamzah), so comparing them mark by mark counts habits of printing as differences of reading: over 26,000 words of
Abu Jafar's. `phon` takes a word down to its consonants and vowels, and `compare` names what is left.
"""

from __future__ import annotations

from difflib import SequenceMatcher

# Pause marks, the sajdah and rub signs, the tatweel.
SIGNS = {chr(c) for c in (0x6D6, 0x6D7, 0x6D8, 0x6D9, 0x6DA, 0x6DB, 0x6DC, 0x6DE, 0x6E9, 0x640)}
FATHA, DAMMA, KASRA, SUKUN, SHADDAH = "\u064E", "\u064F", "\u0650", "\u06E1", "\u0651"
TANWEEN = {"\u064B": "aN", "\u0657": "aN", "\u064C": "uN", "\u065E": "uN", "\u064D": "iN", "\u0656": "iN"}
SEATED = set("ءأإؤئ")
# A hamzah said in full, one eased, one a print writes as a bare alef's vowel.
HAMZAHS = {"'", "~", "0"}

_SEAT = {"أ": "ا", "إ": "ا", "آ": "ا", "ٱ": "ا", "ؤ": "و", "ئ": "ى", "ي": "ى", "ی": "ى", "ة": "ه"}
_SHAPE = {"ت": "ب", "ث": "ب", "ن": "ب", "ى": "ب", "ج": "ح", "خ": "ح", "ذ": "د", "ز": "ر", "ش": "س", "ض": "ص",
          "ظ": "ط", "غ": "ع", "ق": "ف"}
_LAST = {"ت": "ب", "ث": "ب", "ن": "ن", "ى": "ى", "ق": "ق", "ف": "ف"}


def words(text: str) -> list[str]:
    """The words of an ayah, without the signs that stand alone."""
    text = text.replace("\u00a0", " ")
    for mark in "\u200f\u200e\u200d\u200c":
        text = text.replace(mark, "")
    return [w for w in text.split() if any(0x621 <= ord(c) <= 0x64A or 0x66E <= ord(c) <= 0x6D3 for c in w)]


def letters(word: str) -> str:
    """The letters on the line with their dots, a hamzah's seat for the hamzah: the word without its tashkeel."""
    return "".join(_SEAT.get(c, c) for c in word
                   if c not in "ءـ" and (0x621 <= ord(c) <= 0x64A or c in "ٱیک\u066E\u066F\u06A1\u06BA"))


def shape(word: str) -> str:
    """The bare shape: the letters without their dots, as the first copies were written."""
    found = letters(word)
    return "".join(_LAST.get(c, _SHAPE.get(c, c)) if i == len(found) - 1 else _SHAPE.get(c, c) for i, c in enumerate(found))


def without_long_vowels(word: str) -> str:
    return shape("".join(c for c in letters(word) if c not in "اوى"))


def _units(word: str) -> list[list[str]]:
    units: list[list[str]] = []
    for c in "".join(c for c in word if c not in SIGNS).replace("\u06E4", "\u0653"):
        if 0x621 <= ord(c) <= 0x64A or c in "ٱٮیۥۦۧۨ":
            units.append([c, ""])
        elif units:
            units[-1][1] += c
        else:
            units.append(["?", c])
    return units


def phon(word: str) -> list[list[str]]:
    """[kind, value, flags]: C a consonant, V a short vowel, L a long one, N a tanween, W a joining alef.
    Flags: s doubled, l leaned (imalah, taqlil), m ishmam, q a small long-vowel letter."""
    units, out = _units(word), []
    count = len(units)
    marked = any(c in FATHA + DAMMA + KASRA + SUKUN + SHADDAH or c in TANWEEN for c in word)
    for i, (base, marks) in enumerate(units):
        following = units[i + 1][0] if i + 1 < count else ""
        dagger = "\u0670" in marks
        lean = "l" if "\u065C" in marks or "\u06EA" in marks else ""
        dot = "\u06EC" in marks or "\u06EA" in marks
        doubled = "s" if SHADDAH in marks else ""
        vowel = "a" if FATHA in marks else "u" if DAMMA in marks else "i" if KASRA in marks else ""
        tanween = next((TANWEEN[c] for c in marks if c in TANWEEN), "")
        if ("\u06E2" in marks or "\u06ED" in marks) and vowel:      # the small meem of an iqlab tanween
            tanween, vowel = vowel + "N", ""
        silent = any(c in marks for c in "\u0652\u06DF\u06E0")
        last = out[-1] if out else None
        if base == "ٱ":
            out.append(["C", "~", ""] if dagger else ["W", "", ""])
            continue
        if base == "ا":
            if vowel and (dot or "\u06DF" in marks):
                out.append(["W", "", ""])
                continue
            if dot:
                out.append(["C", "~", ""])
            elif "\u06DF" in marks and i == 0:
                out.append(["C", "~", ""])
                vowel = "u"
            elif vowel:
                out.append(["C", "0", ""])
            elif silent:
                continue
            else:
                if last and last[0] == "V" and last[1] == "a":
                    last[0] = "L"
                elif last and last[0] == "N":
                    pass
                elif dagger:
                    out += [["C", "0", ""], ["L", "a", ""]]
                    continue
                elif last is None or last[0] == "C" and following:
                    out.append(["W", "", ""])
                if tanween:
                    out.append(["N", tanween, ""])
                if lean and last and last[0] == "L":
                    last[2] = lean
                continue
        elif base in SEATED:
            out.append(["C", "~" if dot else "'", doubled])
        elif base in "ۥۦ":
            want = "u" if base == "ۥ" else "i"
            if last and last[0] == "V" and last[1] == want:
                last[0] = "L"
                last[2] += "q"
            else:
                out.append(["L", want, "q"])
            continue
        elif base == "ۧ":
            if vowel or doubled:
                out.append(["C", "y", doubled])
            else:
                if last and last[0] == "V" and last[1] == "i":
                    last[0] = "L"
                continue
        elif base == "ۨ":
            out.append(["C", "n", ""])
        elif base in "ويىی":
            glide, long = ("w", "u") if base == "و" else ("y", "i")
            seat = "\u0654" in marks
            if seat:
                out.append(["C", "~" if dot else "'", doubled])
            elif lean and not vowel and base in "وي":
                out += [["C", glide, doubled], ["L" if dagger else "V", "a", "l"]]
                continue
            elif dagger and not vowel:
                if last and last[0] == "V" and last[1] == "a":
                    last[0] = "L"
                    last[2] += lean
                elif last and last[0] == "C":
                    out.append(["L", "a", "l" if lean or "l" in last[2] else ""])
                continue
            elif vowel or doubled or tanween or SUKUN in marks:
                out.append(["C", glide, doubled])
            elif silent:
                continue
            elif dot or lean:
                out.append(["C", "~", ""])
            else:
                if last and last[0] == "V" and last[1] == long:
                    last[0] = "L"
                elif last and last[0] == "V" and last[1] == "a" and base != "و":
                    last[0] = "L"
                elif last and last[0] in "LN":
                    pass
                elif last and last[0] == "C" and i == count - 1:
                    out.append(["L", long, ""])
                else:
                    out.append(["C", glide, ""])
                continue
            if not seat and not (vowel or tanween):
                continue
        else:
            out.append(["C", {"ة": "ة", "ٮ": "~"}.get(base, base), doubled])
        if "\u06EC" in marks and base not in SEATED | set("اويىیٮ") and not vowel:
            vowel = "i"
            out[-1][2] += "m"
        if lean and not vowel and not tanween and base not in "ىی" and marked:
            vowel = "a"
        if vowel:
            out.append(["V", vowel, lean])
        if tanween:
            out.append(["N", tanween, ""])
        if dagger:
            if out[-1][0] == "V" and out[-1][1] == "a":
                out[-1][0] = "L"
            else:
                out.append(["L", "a", ""])
    return out


def _canon(sounds: list[list[str]]) -> list[list[str]]:
    """The doubled lam of ٱلَّذِينَ and ٱللَّهِ, which some prints leave plain, taken out of both."""
    sounds, out, i = [list(s) for s in sounds], [], 0
    while i < len(sounds):
        here = sounds[i]
        out.append(here)
        if here[:2] == ["C", "ل"] and "s" in here[2] and i > 0 and i + 1 < len(sounds) and sounds[i + 1][:2] == ["V", "a"]:
            before = sounds[i - 1]
            after = sounds[i + 2][1] if i + 2 < len(sounds) else None
            if before[0] == "W" or before[:2] == ["V", "i"] and after in ("ه", "ذ") or before[:2] == ["V", "a"] and after == "ذ":
                here[2] = ""
                i += 2
                continue
        i += 1
    return out


def _key(sound: list[str]) -> tuple[str, str, str]:
    kind, value, flags = sound
    return kind, "ت" if kind == "C" and value == "ة" else value, "s" if "s" in flags and kind == "C" else ""


def _two_hamzahs(sounds: list[list[str]]) -> bool:
    heard = [s for s in sounds if s[0] != "W"]
    return (len(heard) > 2 and heard[0][0] == "C" and heard[0][1] in HAMZAHS and heard[1][0] in "VL"
            and heard[2][0] == "C" and heard[2][1] in HAMZAHS)


def _same_joining_alef(hafs: str, other: str) -> str:
    """The other print's joining alef (اَ۬, bare ا) written the way Hafs's writes it, where Hafs has one."""
    before = len([c for c in hafs[:hafs.index("ٱ")] if c in "وفبكلتسء"])
    seen, out, i, done = 0, "", 0, False
    while i < len(other):
        c = other[i]
        if not done and c == "ا" and seen == before:
            out, done, i = out + "ٱ", True, i + 1
            while i < len(other) and other[i] in FATHA + DAMMA + KASRA + "\u06EC\u06DF\u06EA":
                i += 1
            continue
        if 0x621 <= ord(c) <= 0x64A:
            seen += 1
        out += c
        i += 1
    return out


def compare(hafs: str, other: str, hafs_next: str = "", other_next: str = "") -> set[str]:
    """What stands between two readings of one word: `word` (another vowel, letter or form), or the reader's own rules:
    `lean`, `ishmam`; `hamzah`, `naql`; `merge`, `bigmerge`, `joinvowel` (where words meet); `meem`, `ha`, `hum`, `yaa`
    (the endings of the pronouns); `madd`, `ana` (length). Nothing: both say it alike."""
    found: set[str] = set()
    plain = hafs
    hafs = hafs.replace("رَٰءۡ", "رَأۡ")
    if "أَنَا۠" in hafs and "أَنَا۠" not in other:
        hafs = hafs.replace("أَنَا۠", "أَنَا")
        found.add("ana")
    if "ٱ" in hafs and "ٱ" not in other:
        other = _same_joining_alef(hafs, other)
    if not any(c in FATHA + DAMMA + KASRA + SUKUN for c in plain):      # الٓمٓ and the other opening letters
        if "\u065C" in other or "\u06EA" in other:
            found.add("lean")
        if hafs.count("\u0653") != other.count("\u0653"):
            found.add("madd")
        return found

    a, b = _canon(phon(hafs)), _canon(phon(other))
    if (a and b and _two_hamzahs(a) != _two_hamzahs(b) and a[0][0] == b[0][0] == "C"
            and a[0][1] in HAMZAHS and b[0][1] in HAMZAHS):
        found.add("word")                                               # a question against a statement
    if any(s[1] == "0" for s in b):
        found.add("hamzah")
        for sound in b:
            if sound[1] == "0":
                sound[1] = "'"

    opening = [c for c in hafs_next if c not in SIGNS][:2]
    hamzah_next, joining_next = bool(opening) and opening[0] in SEATED, opening[:1] == ["ٱ"]
    if a and b and a[0][0] == b[0][0] == "C" and ("s" in a[0][2]) != ("s" in b[0][2]):
        found.add("merge")
        a[0][2], b[0][2] = a[0][2].replace("s", ""), b[0][2].replace("s", "")
    if sum("l" in s[2] for s in a if s[0] in "VL") != sum("l" in s[2] for s in b if s[0] in "VL"):
        found.add("lean")
    if sum("m" in s[2] for s in a) != sum("m" in s[2] for s in b):
        found.add("ishmam")
    ka, kb = [_key(s) for s in a if s[0] != "W"], [_key(s) for s in b if s[0] != "W"]

    # The endings come off first: the joined meem, the pronoun's vowel, the speaker's yaa.
    def off_meem(k):
        if len(k) >= 2 and k[-2][:2] == ("C", "م") and k[-1][:2] in (("L", "u"), ("V", "u"), ("V", "i")):
            return k[:-1], k[-1][:2]
        return k, None

    if ka != kb:
        (sa, ea), (sb, eb) = off_meem(ka), off_meem(kb)
        if ea != eb and sa and sb and sa[-1][:2] == sb[-1][:2] == ("C", "م") and len(sa) > 2:
            found.add("meem")
            ka, kb = sa, sb
        elif ea:
            ka, kb = sa, sb

    def one_pronoun(k):
        k = list(k)
        for i in range(len(k) - 1):
            if k[i][1] == "ه" and k[i + 1][:2] in (("V", "u"), ("V", "i")) and (i + 2 >= len(k) or k[i + 2][1] in ("م", "ن")):
                k[i + 1] = ("V", "I", "")
        return k

    def to_haa(k):
        if k[-1][1] == "ه":
            return k
        if k[-2][1] == "ه" and k[-1][0] in "VL" and k[-1][1] in "ui":
            return k[:-1]
        return None

    if ka != kb and one_pronoun(ka) == one_pronoun(kb):
        found.add("hum" if ka[-1][1] in ("م", "ن") else "ha")
        ka = kb
    elif ka != kb and len(ka) > 1 and len(kb) > 1:
        ha, hb = to_haa(ka), to_haa(kb)
        if ha and hb and (ha != ka or hb != kb) and ka[len(ha):] != kb[len(hb):]:
            found.add("ha")
            ka, kb = ha, hb

    def off_yaa(k):
        if len(k) > 2 and k[-1][:2] == ("V", "a") and k[-2][1] == "y" and k[-3][:2] == ("V", "i"):
            return k[:-3], "iya"
        if k and k[-1][:2] in (("L", "i"), ("V", "i")):
            return k[:-1], k[-1][0]
        return k, None

    if ka != kb:
        (sa, ea), (sb, eb) = off_yaa(ka), off_yaa(kb)
        if ea and eb and ea != eb:
            found.add("yaa")
            ka, kb = sa, sb
        elif ka and kb and (kb[-1][:2] == ("L", "i") and ka == kb[:-1] or ka[-1][:2] == ("L", "i") and kb == ka[:-1]
                            or len(ka) > 1 and ka[-1][:2] == ("V", "a") and ka[-2][1] == "y" and kb == ka[:-1]):
            found.add("yaa")
            ka = kb
    if ka != kb and ka and kb:
        if kb[:-1] == ka and kb[-1][0] == "V" and hamzah_next:
            found.add("naql")
            kb = ka
        elif ka[:-1] == kb and ka[-1][0] == "V":
            found.add("bigmerge")
            ka = kb
        elif (1 < len(ka) == len(kb) <= 6 and ka[:-1] == kb[:-1] and ka[-1][0] == kb[-1][0] == "V" and joining_next
              and ka[-2][0] == "C"):
            found.add("joinvowel")
    doubled_next = SHADDAH in "".join(c for c in other_next if c not in SIGNS)[1:3]
    if ka != kb and ka and kb and ka[-1][0] == "V" and kb[-1][0] == "C" and doubled_next:
        found.add("bigmerge")
        ka = ka[:-1]
    if ka != kb:                                                        # خَلَقكُّمۡ: the qaf into the kaf of its own word
        for i in range(len(kb) - 1):
            if (kb[i][0] == kb[i + 1][0] == "C" and kb[i + 1][2] == "s" and kb[i][1] in "قك" and i < len(ka) - 2
                    and ka[i] == kb[i] and ka[i + 1][0] == "V" and ka[i + 2][:2] == kb[i + 1][:2]):
                ka = ka[:i + 1] + [kb[i + 1]] + ka[i + 3:]
                found.add("bigmerge")
                break
    if ka != kb:
        for tag, i1, i2, j1, j2 in SequenceMatcher(None, ka, kb, autojunk=False).get_opcodes():
            if tag == "equal":
                continue
            left, right = ka[i1:i2], kb[j1:j2]
            both = left + right
            if (len(left) == len(right) == 1 and left[0][:2] == right[0][:2] and left[0][0] == "C" and right[0][2] == "s"
                    and j1 > 0 and kb[j1 - 1][0] == "C" and kb[j1 - 1][1] in "ذدتثطق"):
                found.add("merge")
            elif any(s[0] == "C" and s[1] in HAMZAHS for s in both):
                rest = [s for s in both if not (s[0] == "C" and s[1] in HAMZAHS | {"w", "y"}) and s[0] not in "VL"]
                found.add("hamzah" if all(s[1] == "y" for s in rest) else "word")
            else:
                beside_other = kb[max(0, j1 - 1):j1] + kb[j2:j2 + 1]
                beside_hafs = ka[max(0, i1 - 1):i1] + ka[i2:i2 + 1]
                eased = any(s[1] in {"~", "0"} for s in beside_other)
                lost = (any(s[1] == "'" for s in beside_hafs) and all(s[0] in "VL" for s in both)
                        and ka.count(("C", "'", "")) != kb.count(("C", "'", "")))
                found.add("hamzah" if eased or lost else "word")
    if hafs.count("\u0653") + hafs.count("\u06E4") != other.count("\u0653") + other.count("\u06E4"):
        found.add("madd")
    return found
