#!/usr/bin/env python3
"""The app's own Quran transliteration: the Hafs text of this app, read letter by letter into the
same marked English letters the rest of the app uses (Library of Congress: ḥ ṣ ḍ ṭ ẓ ʿ ʾ ā ī ū).

    Bismi llāhi r-raḥmāni r-raḥīm
    Iyyāka naʿbudu wa-iyyāka nastaʿīn

ONE LATIN WORD PER ARABIC WORD. The ayah line and the word card are both made here, so they can never
disagree. The line pauses at the end of the ayah ("r-raḥīm"); the card gives the word its full ending
("r-raḥīmi"), because the card shows that ending in Arabic.

SPELLED AS WRITTEN, not as it sounds in connected recitation: "hudan min rabbihim", never "hudam mir
rabbihim". The rules of recitation are what the tajweed colors teach. Two things are written as they
are read, because a reader cannot get them any other way: the article before a sun letter
("ar-raḥmān") and the vowel a joining alif drops ("fī l-arḍi").

  * ʾ (hamza) is written inside a word and at its end, and left out where it opens the word.
  * A one-letter prefix is joined with a hyphen: wa- fa- bi- li- ka- sa- la- a- yā- (cut with
    WordGrammar.json.xz, the Quranic Arabic Corpus), except before a pronoun: bihī, lahum.
  * tanween before a joining alif takes the "i" it is read with: "nūḥuni bnahū".
  * the opening letters are named: "Alif-lām-mīm".

CHECK. `check()` reads every ayah a second way, as it sounds ("hudam mir rabbihim"), and compares that
with quran-json's machine-made transliteration (github.com/risan/quran-json), which was made from a
different text by different code. Both readings come from the same function, so what the comparison
proves about the letters and vowels holds for the written form too. Differences are listed, never
silently accepted: SETTLED names each one that was looked at and why.

    python3 Scripts/quran_transliteration.py               # prints a few ayahs and the self checks
    python3 Scripts/quran_transliteration.py --check FILE  # compares with quran-json's en.json
"""

from __future__ import annotations

import json
import lzma
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
QURAN_JSON = ROOT.parent / "Quran-Tajweed-Engine" / "sources" / "Quran.json"
GRAMMAR = ROOT / "Resources" / "Data" / "Quran" / "WordGrammar.json.xz"

CONSONANTS = {
    "ب": "b", "ت": "t", "ث": "th", "ج": "j", "ح": "ḥ", "خ": "kh", "د": "d", "ذ": "dh", "ر": "r", "ز": "z",
    "س": "s", "ش": "sh", "ص": "ṣ", "ض": "ḍ", "ط": "ṭ", "ظ": "ẓ", "ع": "ʿ", "غ": "gh", "ف": "f", "ق": "q",
    "ك": "k", "ل": "l", "م": "m", "ن": "n", "ه": "h", "و": "w", "ي": "y", "ة": "t",
    "ء": "ʾ", "أ": "ʾ", "إ": "ʾ", "ؤ": "ʾ", "ئ": "ʾ",
}
HAMZAS = set("ءأإؤئ")
SUN = set("تثدذرزسشصضطظلن")
TATWEEL, WASLA, ALIF, MAQSURAH = "ـ", "ٱ", "ا", "ى"
SMALL_WAW, SMALL_YA, SMALL_YA2, SMALL_NUN = "ۥ", "ۦ", "ۧ", "ۨ"
BASE = set(CONSONANTS) | {TATWEEL, WASLA, ALIF, MAQSURAH, SMALL_WAW, SMALL_YA, SMALL_YA2, SMALL_NUN}

FATHA, KASRA, DAMMA, SHADDA, SUKUN = "\u064e", "\u0650", "\u064f", "\u0651", "\u06e1"
SILENT, SILENT_IN_JOINING = "\u0652", "\u06e0"       # the small circle and the small rectangle
DAGGER, MADDAH, HAMZA_ABOVE, HAMZA_BELOW = "\u0670", "\u0653", "\u0654", "\u0655"
SMALL_MEEM, SMALL_LOW_MEEM, SMALL_SEEN, IMALAH = "\u06e2", "\u06ed", "\u06dc", "\u06ea"
FATHATAN = {"\u064b", "\u0657"}
DAMMATAN = {"\u064c", "\u065e"}
KASRATAN = {"\u064d", "\u0656"}
PLAIN_TANWEEN = {"\u064b", "\u064c", "\u064d"}
TANWEEN = FATHATAN | DAMMATAN | KASRATAN
PAUSE_MARKS = {"\u06d6", "\u06d7", "\u06d8", "\u06da", "\u06db", SMALL_SEEN}
VOWELS = {FATHA, KASRA, DAMMA}
LONG = {"a": "ā", "i": "ī", "u": "ū"}

OPENINGS = {
    "الم": "alif-lām-mīm", "المص": "alif-lām-mīm-ṣād", "الر": "alif-lām-rā", "المر": "alif-lām-mīm-rā",
    "كهيعص": "kāf-hā-yā-ʿayn-ṣād", "طه": "ṭā-hā", "طسم": "ṭā-sīn-mīm", "طس": "ṭā-sīn", "يس": "yā-sīn",
    "ص": "ṣād", "حم": "ḥā-mīm", "عسق": "ʿayn-sīn-qāf", "ق": "qāf", "ن": "nūn",
}
OPENING_AYAHS = {(s, 1) for s in (2, 3, 7, 10, 11, 12, 13, 14, 15, 19, 20, 26, 27, 28, 29, 30, 31, 32, 36, 38,
                                  40, 41, 42, 43, 44, 45, 46, 50, 68)} | {(42, 2)}

# Words whose spelling in the mushaf carries more, or less, than its reading. (surah, ayah, token): how
# it is read. Each one was looked at by hand.
READ_AS = {
    (2, 72): {3: "fa-ddāraʾtum"},             # the alif over the raa is only the hamza's seat
    (7, 196): {1: "waliyyiya"},               # three yaas, one of them written small
    (17, 7): {11: "li-yasūʾū"},               # the long u before the hamza is not written
    (41, 44): {8: "a-aʿjamiyyun"},            # the second hamza is eased, so the mushaf writes an alif
}
# A joining alif opened with "u" is regular (udʿu, uqtulū); these take "i" though a damma follows.
OPENS_WITH_I = re.compile("ٱ(سۡم|مۡرُ|مۡش|بۡن|قۡض|ئۡت|مۡض|ل)")


def units(word: str) -> list[tuple[str, set[str]]]:
    out: list[tuple[str, set[str]]] = []
    for ch in word:
        if ch in BASE:
            out.append((ch, set()))
        elif out:
            out[-1][1].add(ch)
    return out


def is_word(token: str) -> bool:
    return any(ch in CONSONANTS or ch in (WASLA, ALIF) for ch in token)


def is_name_of_allah(u, i) -> bool:
    """Whether unit i is the second lam of الله (its alif is never written in the mushaf)."""
    if i == 0 or i + 1 >= len(u) or u[i][0] != "ل" or not {SHADDA, FATHA} <= u[i][1]:
        return False
    after = u[i + 1:]
    if after[0][0] != "ه" or SUKUN in after[0][1]:
        return False
    if len(after) > 1 and not (len(after) == 2 and after[1][0] == "م" and SHADDA in after[1][1]):
        return False                                             # ٱللَّهَبِ is the flame
    return u[i - 1][0] == "ل" and (i >= 2 and u[i - 2][0] in (WASLA, ALIF) or KASRA in u[i - 1][1])


def read(tokens, index, *, opens, pauses, sounds=False, hyphens=()):
    """The Latin word for tokens[index].

    opens: nothing is read before it (its joining alif is sounded). pauses: the reader stops on it.
    sounds: write what is heard across words too (only the check asks for it). hyphens: how many of the
    word's letters each prefix ends after."""
    u = units(tokens[index])
    following = units(tokens[index + 1]) if index + 1 < len(tokens) and not pauses else []
    joined = index > 0 and not opens
    pieces = [""] * len(u)
    melted = -1

    def text():
        return "".join(pieces)

    def lengthen(vowel):
        for at in range(len(pieces) - 1, -1, -1):
            if pieces[at]:
                if pieces[at].endswith(vowel):
                    pieces[at] = pieces[at][:-1] + LONG[vowel]
                    return True
                return False
        return False

    n = len(u)
    while n > 1 and SILENT in u[n - 1][1]:
        n -= 1                                                   # ٱمۡرُؤٌاْ: a letter that is never read
    for i, (letter, marks) in enumerate(u[:n]):
        last = i == n - 1
        after = u[i + 1] if not last else (following[0] if following else None)
        before = u[i - 1] if i else None
        if SILENT in marks:
            continue
        if SILENT_IN_JOINING in marks:
            if pauses and last:
                lengthen("a")
            continue
        if letter == TATWEEL:
            if marks & {HAMZA_ABOVE, HAMZA_BELOW}:
                letter = "ء"
            elif DAGGER in marks:
                if not lengthen("a"):
                    pieces[i] = "ā"
                continue
            else:
                pieces[i] = "a" if FATHA in marks else "i" if KASRA in marks else "u" if DAMMA in marks else ""
                continue
        if letter in "يىوۧ" and HAMZA_BELOW in marks or letter == "و" and HAMZA_ABOVE in marks \
                or letter in "يى" and HAMZA_ABOVE in marks:
            # The letter is only the hamza's seat: تِلۡقَآيِٕ, ٱللُّؤۡلُوِٕ, ٱمۡرِيٕٖ.
            letter = "ء"
        if letter == WASLA:
            if i == 0 and opens:
                lam = n > 1 and u[1][0] == "ل"
                if lam and (not u[1][1] & VOWELS or SHADDA in u[1][1]):
                    pieces[i] = "a"
                else:
                    # The vowel follows the third letter, and a doubled letter is two letters:
                    # ٱتَّقُواْ is ittaqū, ٱتُّبِعُواْ is uttubiʿū.
                    third = u[1][1] if n > 1 and SHADDA in u[1][1] else u[2][1] if n > 2 else set()
                    pieces[i] = "u" if DAMMA in third and not OPENS_WITH_I.match(tokens[index]) else "i"
                    if n > 1 and u[1][0] in "ئؤأ" and not u[1][1] & VOWELS:
                        # A still hamza after it melts into a long vowel: ٱئۡتُونِي is ītūnī.
                        pieces[i] = {"u": "ū", "i": "ī"}[pieces[i]]
                        melted = i + 1
            continue
        if i == melted:
            continue
        if letter == ALIF:
            if before and (before[1] & FATHATAN or SMALL_MEEM in before[1]):
                continue
            lengthen("a")
            continue
        if letter == MAQSURAH:
            if before and before[1] & TANWEEN:
                continue
            if before and IMALAH in before[1]:
                pieces[i] = "ē"
                continue
            lengthen("a")
            continue
        if letter == SMALL_WAW:
            if pauses and last:
                pieces[i - 1] = pieces[i - 1].removesuffix("u")
            else:
                lengthen("u")
            continue
        if letter in (SMALL_YA, SMALL_YA2):
            if marks & VOWELS:
                vowel = "a" if FATHA in marks else "i" if KASRA in marks else "u"
                if pauses and last:
                    if text().endswith("i"):
                        lengthen("i")
                else:
                    pieces[i] = "y" + vowel
            elif pauses and last:
                pieces[i - 1] = pieces[i - 1].removesuffix("i")
            else:
                lengthen("i")
            continue
        if letter == SMALL_NUN:
            pieces[i] = "n"
            continue

        bare = not (marks - {MADDAH} - PAUSE_MARKS)
        if letter == "و" and bare and lengthen("u"):
            continue
        if letter == "ي" and bare and lengthen("i"):
            continue
        if letter in "وي" and DAGGER in marks and FATHA not in marks:
            if not lengthen("a"):
                pieces[i] = "ā"
            continue

        latin = CONSONANTS[letter]
        if letter == "ص" and SMALL_SEEN in marks:
            latin = "s"
        if letter == "ة" and pauses and last:
            latin = "h"

        if bare and after and SHADDA in after[1] and SMALL_SEEN not in marks:
            if letter == "ل" and not last:
                continue                                         # the article, read as its sun letter
            if sounds:
                continue
        elif bare and sounds and letter == "ن" and last and after and after[0] in "وي":
            pieces[i] = CONSONANTS[after[0]]
            continue
        if sounds and letter == "ن" and SMALL_MEEM in marks and not marks & VOWELS:
            latin = "m"

        head = latin
        if SHADDA in marks:
            if i == 0:
                head = latin * 2 if joined and sounds and len(latin) == 1 else \
                    latin + latin if joined and sounds else latin
            elif not sounds and before and before[0] in CONSONANTS and before[0] != "ل" \
                    and not before[1] - PAUSE_MARKS and pieces[i - 1]:
                head = latin                                     # عَبَدتُّمۡ: both letters are written
            else:
                head = latin + latin
        if letter in HAMZAS or letter == "ء":
            if i == 0:
                head = ""

        long = DAGGER in marks or (letter == "أ" and MADDAH in marks)
        vowel = ""
        if FATHA in marks:
            vowel = "ā" if long or is_name_of_allah(u, i) else "a"
        elif long and letter not in "وي":
            vowel = "ā"
        elif KASRA in marks:
            vowel = "i"
        elif DAMMA in marks:
            vowel = "u"

        ends = last or (i == n - 2 and u[n - 1][0] in (ALIF, MAQSURAH) and (marks & FATHATAN or SMALL_MEEM in marks))
        if ends:
            meem = SMALL_MEEM in marks or SMALL_LOW_MEEM in marks
            tanween = bool(marks & TANWEEN) or (meem and bool(marks & VOWELS))
            if marks & FATHATAN:
                vowel = "a"
            elif marks & KASRATAN:
                vowel = "i"
            elif marks & DAMMATAN:
                vowel = "u"
            if tanween:
                if pauses:
                    vowel = "ā" if vowel == "a" and letter != "ة" else ""
                elif not sounds:
                    vowel += "n"
                    if after and following and following[0][0] == WASLA:
                        vowel += "i"
                elif following and SHADDA in following[0][1]:
                    pass
                elif following and following[0][0] in "وي" and not marks & PLAIN_TANWEEN:
                    vowel += CONSONANTS[following[0][0]]
                elif meem:
                    vowel += "m"
                else:
                    vowel += "n" + ("i" if following and following[0][0] == WASLA else "")
            elif pauses and last and vowel in ("a", "i", "u"):
                vowel = ""
        elif marks & FATHATAN:
            vowel = "an"
        if IMALAH in marks:
            vowel = ""
        pieces[i] = head + vowel

    if sounds:
        out = text()
        if following and following[0][0] == WASLA and out and out[-1] in "āīūē":
            out = out[:-1] + {"ā": "a", "ī": "i", "ū": "u", "ē": "e"}[out[-1]]
        return out
    return hyphenate(u, pieces, hyphens)


def hyphenate(u, pieces, cuts):
    """Join the prefixes: cuts holds, for each, the number of units it ends after."""
    pieces = list(pieces)
    for cut in cuts:
        if cut >= len(u):
            continue
        letter, marks = u[cut - 1]
        if letter == "ل" and not pieces[cut - 1] and SHADDA in u[cut][1]:
            # The article before a sun letter: its lam is read as that letter, so the letter's first
            # half stands for the article ("r-raḥmān").
            sun = CONSONANTS.get(u[cut][0], "")
            if sun and pieces[cut].startswith(sun * 2):
                pieces[cut - 1] = sun
                pieces[cut] = pieces[cut][len(sun):]
        elif letter == "ل" and SHADDA in marks and pieces[cut - 1].startswith("ll"):
            # ٱلَّيۡلِ: one written lam for the article's and the word's own.
            pieces[cut - 1] = "l-" + pieces[cut - 1][1:]
            continue
        pieces[cut - 1] += "-"
        # An opening hamza is left out before its vowel ("wa-aʿriḍ"), but a still one is a letter of
        # the word and stays ("wa-ʾmur", "fa-ʾtū").
        if pieces[cut].startswith("ʾ") and "".join(pieces[cut:])[1:2] in set("aiuāīū"):
            pieces[cut] = pieces[cut][1:]
    out = "".join(pieces)
    return out.replace("--", "-")


# ---------------------------------------------------------------------------------------- prefixes

GRAMMAR_BASE = re.compile("[ء-غف-يٱٮٯی]")               # build_word_grammar.BASE_LETTER


class Grammar:
    def __init__(self):
        data = json.loads(lzma.decompress(GRAMMAR.read_bytes()))
        self.signatures, self.forms, self.words = data["sig"], data["forms"], data["w"]

    def cuts(self, surah: int, ayah: int, token: int, text: str) -> tuple[int, ...]:
        """After how many of the token's units each of its prefixes ends."""
        rows = self.words[str(surah)][ayah - 1]
        row = rows[token] if token < len(rows) else []
        segments = []
        for sig, count in zip(row[0::2], row[1::2]):
            if count < 0:
                count = sum(1 for ch in self.forms[-count - 1] if GRAMMAR_BASE.match(ch))
            segments.append((self.signatures[sig].split("|"), count))
        if not segments:
            return ()
        # Where each grammar letter sits among this script's units (a tatweel or a small waw is a unit
        # here and no letter there).
        all_units = units(text)
        positions = [i for i, (letter, _) in enumerate(all_units) if GRAMMAR_BASE.match(letter)]
        cuts, letters = [], 0
        for at, (signature, count) in enumerate(segments):
            letters += count
            if signature[1] != "p" or at + 1 == len(segments):
                continue
            following = segments[at + 1][0]
            if signature[0] == "P" and following[0] == "PRON" or signature[2] == "ka+" and following[0] == "DEM":
                continue                                          # bihī, lahum, kadhālika
            if signature[2] == "ha+" and following[0] != "PRON":
                continue                                          # halumma is one word
            if not count or letters >= len(positions):
                continue
            cut = positions[letters - 1] + 1
            # A tatweel belongs to the prefix, unless it carries the hamza that opens the word itself.
            while all_units[cut][0] == TATWEEL and not all_units[cut][1] & {HAMZA_ABOVE, HAMZA_BELOW}:
                cut += 1
            cuts.append(cut)
        return tuple(dict.fromkeys(cuts))


# ------------------------------------------------------------------------------------------- lines

BISMI = "bi-smi"


def words(surah: int, ayah: int, text: str, grammar: Grammar) -> tuple[list[str], str]:
    """(the word card's Latin for every whitespace token of the ayah, "" for a token that is no word;
    the ayah's line)."""
    tokens = [t for t in re.split(r"\s+", text.strip()) if t]
    real = [i for i, t in enumerate(tokens) if is_word(t)]
    spoken = [tokens[i] for i in real]
    card = [""] * len(tokens)
    line = []
    overrides = READ_AS.get((surah, ayah), {})
    opens = True
    for at, i in enumerate(real):
        if at == 0 and (surah, ayah) in OPENING_AYAHS:
            key = "".join(ch for ch in tokens[i] if ch in CONSONANTS or ch == ALIF)
            card[i] = OPENINGS[key]
            line.append(card[i])
            continue
        cuts = grammar.cuts(surah, ayah, i, tokens[i])
        opens = at == 0 or (at == 1 and (surah, ayah) in OPENING_AYAHS)
        full = overrides.get(i) or read(spoken, at, opens=opens, pauses=False, hyphens=cuts)
        ending = at == len(real) - 1
        stopped = overrides.get(i) or read(spoken, at, opens=opens, pauses=ending, hyphens=cuts)
        if full == BISMI:
            full = stopped = "bismi"
        card[i] = full
        if not opens and tokens[i].startswith("ٱ") and i not in overrides and not re.match("(?:[lrnszdtṣṭḍẓ]|sh|dh|th)-|llāh", full):
            # A verb or a noun of its own, shown alone on its card: istaghfirū, where the line reads on
            # from the word before (thumma staghfirū). The article and Allah's name stay joined.
            card[i] = read(spoken, at, opens=True, pauses=False, hyphens=cuts)
        line.append(stopped)
    return card, capitalized(" ".join(line))


def capitalized(text: str) -> str:
    for i, ch in enumerate(text):
        if ch.isalpha() and ch not in "ʿʾ":
            return text[:i] + ch.upper() + text[i + 1:]
    return text


def quran():
    return json.loads(QURAN_JSON.read_text(encoding="utf-8"))


# ------------------------------------------------------------------------------------------- check

# Where the two readings differ and this app's text settles it, by ayah.
SETTLED: dict[tuple[int, int], str] = {
    (2, 72): "fa-ddāraʾtum: the dāl carries the dagger alif, long; quran-json reads it short",
    (2, 96): "ḥayātin: written with a wāw, read ā; quran-json has it, and only its ī after the tanwīn differs",
    (3, 30): "muḥḍaran is read on, not stopped at: there is no pause sign after it",
    (3, 112): "l-anbiyāʾa: the small mīm of the iqlāb is a reading rule, the letter is a nūn",
    (7, 196): "waliyyiya llāhu: the yāʾ keeps its fatḥah before llāhu",
    (17, 7): "li-yasūʾū: one long vowel each side of the hamzah",
    (21, 71): "bāraknā fīhā: the alif is read, no lām follows",
    (21, 88): "nunjī l-: the long vowel is written as the script has it, though it is short when joined",
    (25, 49): "li-nuḥyiya bihī: the fatḥah of the second yāʾ is written",
    (26, 14): "dhanbun: written with its nūn; the mīm is the iqlāb",
    (27, 36): "ātāniya llāhu: the small yāʾ and its fatḥah are written",
    (41, 44): "a-aʿjamiyyun: the eased hamzah is written as the word has it",
    (46, 4): "ʾtūnī after s-samāwāti: joined, so the first letter is the hamzah itself",
    (46, 33): "yuḥyiya l-mawtā: the fatḥah is written",
    (59, 7): "fa-ntahū: the wāw is long at the pause",
    (74, 40): "jannātin read on: quran-json joins the tanwīn to the yāʾ of the next word",
    (75, 40): "yuḥyiya l-mawtā: the fatḥah is written",
    (81, 9): "dhanbin: written with its nūn; the mīm is the iqlāb",
}


def compare(path: str) -> list:
    other = {(s["id"], v["id"]): v["transliteration"]
             for s in json.loads(pathlib.Path(path).read_text(encoding="utf-8")) for v in s["verses"]}
    plain = lambda t: re.sub(r"[\s\-…ʾ]", "", t.lower())
    differences = []
    for s in quran():
        for a in s["ayahs"]:
            key = (s["id"], a["id"])
            tokens = [t for t in re.split(r"\s+", a["textArabic"].strip()) if is_word(t)]
            target, at, opens, problem = plain(other[key]), 0, True, None
            for i, token in enumerate(tokens):
                if i == 0 and key in OPENING_AYAHS:
                    name = OPENINGS["".join(ch for ch in token if ch in CONSONANTS or ch == ALIF)].replace("-", "")
                    if not target.startswith(name, at):
                        problem = (token, name, target[at:at + 14])
                        break
                    at += len(name)
                    at += target.startswith(",", at)
                    continue
                ending = i == len(tokens) - 1
                stop = plain(read(tokens, i, opens=opens, pauses=True, sounds=True))
                go = stop if ending else plain(read(tokens, i, opens=opens, pauses=False, sounds=True))
                if target.startswith(stop, at) and (ending and at + len(stop) == len(target)
                                                    or target.startswith(",", at + len(stop))):
                    at += len(stop) + (0 if ending else 1)
                    opens = True
                elif not ending and target.startswith(go, at):
                    at += len(go)
                    opens = False
                else:
                    problem = (token, go, stop, target[at:at + max(len(go), len(stop)) + 4])
                    break
            if problem:
                differences.append((key, problem))
    return differences


def main() -> None:
    if "--check" in sys.argv:
        differences = compare(sys.argv[sys.argv.index("--check") + 1])
        open_ones = [d for d in differences if d[0] not in SETTLED]
        print(f"{6236 - len(differences)} of 6236 ayahs read the same, {len(differences)} differ, "
              f"{len(open_ones)} not settled")
        for key, problem in open_ones:
            print(key, *problem)
        return
    grammar = Grammar()
    want = {(1, 1), (1, 2), (1, 5), (1, 6), (1, 7), (2, 1), (2, 2), (2, 5), (2, 72), (2, 255), (11, 41), (11, 42),
            (12, 11), (18, 1), (20, 1), (41, 44), (53, 50), (92, 1), (103, 1), (103, 3), (112, 1), (112, 4), (114, 1)}
    bad = 0
    for s in quran():
        for a in s["ayahs"]:
            card, line = words(s["id"], a["id"], a["textArabic"], grammar)
            if re.search(r"[^a-zA-ZāīūēḥṣḍṭẓʿʾĀĪŪḤṢḌṬẒ \-]", line) or "  " in line:
                bad += 1
                print("odd letters", s["id"], a["id"], line)
            if (s["id"], a["id"]) in want:
                print(s["id"], a["id"], line, "|", card[-1])
    print("odd lines:", bad)


if __name__ == "__main__":
    main()
