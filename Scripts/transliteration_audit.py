#!/usr/bin/env python3
"""Compares the app's Latin spellings with the Arabic beside them, letter by letter.

    python3 Scripts/transliteration_audit.py            # prints each disagreement; exits 1 if there is one
    python3 Scripts/transliteration_audit.py <folder>   # reads the Swift files of another copy of the project

`transliteration_marks.py --check` finds words with no marks and cannot tell when a mark is wrong: Ḥusayn for
حُصَيْن passes it, and so does ʿāqib for عَقِب. Here the Arabic decides. It reads, and changes nothing:

* every word of an article followed by its Arabic, "ʿaqib (عَقِب)", and every `.term("…", arabic: "…")`;
* every lesson word with its reading, `arabic: "كِتَاب", reading: "kitāb"` (also `text:` and `transliteration:`);
* every root of the word roots page, `root: "ن ص ر", latin: "n-ṣ-r"`;
* every narrator's English name against their Arabic name (consonants only: the case endings are not in the English);
* the Arabic of every dua in the Fortress of the Muslim against the same phrase in the hadith books, and the Arabic of
  that pack and of the qiraat table for marks no letter can carry (two vowels, a doubled shaddah).

A word is judged only when its plain letters are the Arabic's own, so a translation or an English word beside an
Arabic one is passed over. It cannot see a word with no Arabic beside it.
"""
import pathlib
import re
import sys

HERE = pathlib.Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import transliteration_marks as M  # noqa: E402
import transliteration_packs as PACKS  # noqa: E402

PLAIN = str.maketrans("āīūḥṣḍṭẓ", "aiuhsdtz", "ʿʾ")
# one sign for each Arabic letter, so sh, th, dh, kh and gh cannot be read as two
PAIRS = {"sh": "š", "th": "ṯ", "dh": "ḏ", "kh": "ḵ", "gh": "ġ"}
LETTER = dict(zip("بتثجحخدذرزسشصضطظعغفقكلمنه", "btṯjḥḵdḏrzsšṣḍṭẓʿġfqklmnh"))
SHORT = {"\u064e": "a", "\u0650": "i", "\u064f": "u", "\u064b": "a", "\u064d": "i", "\u064c": "u"}
SHADDA = "\u0651"
ARTICLE = re.compile(r"^a(?:sh|th|dh|[lrsntdzṣḍṭẓ])-", re.I)
# Everyday English words the app writes plain, whatever their Arabic (Transliteration Design, "Kept plain").
ALLAH = re.compile(f"ل[\u064e{SHADDA}]{{2}}ه")
MUSHAF = re.compile("[\u06d6-\u06ed\u0610-\u061a]")          # the Quran text's stop signs and small letters
KEPT = {"islam", "quran", "hadith", "madinah", "makkah", "hijrah", "muslim", "istanbul", "almadinah", "jumuah", "talmud"}


def latin(word):
    word = re.sub("iyy$", "ī", re.sub("uww$", "ū", ARTICLE.sub("", word.lower())))
    word = re.sub("sh|th|dh|kh|gh", lambda m: PAIRS[m.group(0)], word)
    word = re.sub(r"ay(?![aiuāīū])", "E", re.sub(r"aw(?![aiuāīū])", "O", word))
    word = re.sub(r"iyy?(?=[aāuū])", "I", re.sub(r"uww?(?=[aāiī])", "U", word))
    return re.sub(r"([^aiuāīū])\1+", r"\1", re.sub(r"[ʾ\-]", "", re.sub("h$", "", word)))


def arabic(word):
    word = re.sub("^وَا(?=ت)", "وَ", re.sub("اَ", "َا", re.sub("[\u0640\u0652\u0653]", "", word))).replace("\u0671", "ا").replace("آ", "\u0621\u064eا").replace("\u0670", "ا")
    word = re.sub("^ا?ل(?=.)", "", word) if re.match("ال", word) else word
    word = re.sub(f"(.){SHADDA}", r"\1\1", re.sub(f"(.)([\u064b-\u0650]){SHADDA}", rf"\1{SHADDA}\2", word))
    out, at = [], 0
    while at < len(word):
        letter, after, last = word[at], word[at + 1:at + 2], at == len(word) - 1
        beyond = word[at + 2:at + 3]
        if letter in SHORT:
            sound = SHORT[letter]
            if sound == "a" and after in ("ا", "ى") and after:
                sound, at = "ā", at + 1
            elif sound == "i" and after == "ي" and beyond not in SHORT:
                sound, at = "ī", at + (2 if beyond == "ي" and word[at + 3:at + 4] == "" else 1)
                if beyond == "ي" and word[at + 1:at + 2] in SHORT:
                    sound = "I"
            elif sound == "u" and after == "و" and beyond not in SHORT:
                sound, at = "ū", at + 1
            elif sound == "a" and after in ("و", "ي") and after and beyond not in SHORT:
                sound, at = {"و": "O", "ي": "E"}[after], at + 1
            out.append(sound)
        elif letter in LETTER:
            out.append(LETTER[letter])
        elif letter in ("و", "ي") and not last:
            out.append({"و": "w", "ي": "y"}[letter])
        elif letter == "ة" and not last:
            out.append("t")
        at += 1
    text = "".join(out)
    text = re.sub("iy(?=[aāuū])", "I", re.sub("uw(?=[aāiī])", "U", text))
    return re.sub(r"([^aiuāīū])\1+", r"\1", re.sub("h$", "", text))


def recited(word, after):
    """The ways a word of a recited line may be read: as spelled; with the long hū or hī; and, before a joined alif,
    with its final long vowel cut short. Allah's long ā and the silent و of أُولَٰئِكَ are not in the spelling."""
    word = re.sub(f"(?<=ل)([\u064e{SHADDA}]{{2}})(?=ه)", r"\1ا", re.sub("^لِل(?=[^ل]*ه)", "لِلل", word)) if ALLAH.search(word) else word
    word = re.sub("^أُوْ?ل", "أُل", re.sub("^وَا(?=ل)", "وَ", word))
    yield word
    yield re.sub("ه\u064f$", "هُو", re.sub("ه\u0650$", "هِي", word))
    if re.match("[ٱا]", after):
        yield re.sub("(?<=[\u064e-\u0650])[ايىو]ا?\u0652?$", "", word)


def bones(text):
    return re.sub("[aiuāīūwyEOIU]", "", text)


def disagree(word, voweled):
    """What the Arabic says, when the word is that Arabic word with a wrong mark; otherwise nothing."""
    if word.lower().translate(PLAIN).replace("-", "") in KEPT or not re.search("[\u064e-\u0650]", voweled):
        return None
    ours, theirs = latin(word), arabic(voweled)
    if bones(ours).translate(PLAIN) != bones(theirs).translate(PLAIN):
        return None                                     # another word: a translation, or a name in English
    if bones(ours) != bones(theirs):
        return theirs
    ours, theirs = (re.findall("[aiuāīū]", re.sub("[EOIU]", "", t)) for t in (ours, theirs))
    if len(ours) != len(theirs):
        return None                                     # a case ending, or a stop: not a mark
    return "".join(theirs) if ours != theirs else None


def articles(root):
    word = r"([A-Za-zāīūḥṣḍṭẓʿʾĀĪŪḤṢḌṬẒ\-]+)"
    signs = "([\u0621-\u0652\u0670\u0671]{3,})"
    beside = re.compile(rf"{word}\*{{0,2}} \({signs}\)|\.term\(\"{word}\", arabic: \"{signs}\"")
    lesson = re.compile(r'\b(?:arabic|arabicText|text|word): "([^"\\]*)"(?:,\s*(?:surah|ayah): \d+)*,\s*'
                        r'(?:reading|transliteration): "([^"\\]*)"')
    roots = re.compile(r'word: "([^"]+)", arabic: "[^"]*", root: "([^"]*)", latin: "([^"]*)"')
    for path in sorted((root / "iPhone").rglob("*.swift")):
        for number, line in enumerate(path.read_text(encoding="utf-8").splitlines(), 1):
            for a, b, c, d in beside.findall(line):
                yield f"{path.name}:{number}", a or c, b or d, disagree(a or c, b or d)
            for voweled, reading in lesson.findall(line):
                ours, theirs = reading.split(), re.findall("[\u0621-\u0671]+", MUSHAF.sub("", voweled))
                for a, b, after in zip(ours, theirs, theirs[1:] + [""]) if len(ours) == len(theirs) else ():
                    a = a.strip(".,;:!?()")
                    said = [disagree(a, way) for way in recited(b, after)]
                    yield f"{path.name}:{number}", a, b, None if None in said else said[0]
                    if re.search("['‘’`]", a):
                        yield f"{path.name}:{number}", a, b, arabic(b)      # an apostrophe says neither ʿayn nor hamzah
            for name, radicals, spelled in roots.findall(line):
                right = "-".join(M._LETTERS.get(r, "?") for r in radicals.split())
                yield f"{path.name}:{number}", f"{name}: {spelled}", radicals, right if right != spelled else None


def narrators():
    import build_hadith_chains as CHAINS
    _, blocks, fields = CHAINS.read_container(PACKS.DATA / "Hadith/HadithNarrators.qpk")
    for row_id, payload in CHAINS.rows_of(blocks[0], fields[7]):
        row = PACKS.parsed_narrator(row_id, payload)
        ours, theirs = row["english"].split(), row["name"].split()
        for word, voweled in zip(ours, theirs) if len(ours) == len(theirs) else ():
            a, b = bones(latin(word)), bones(arabic(voweled))
            yield f"narrator {int(row_id)}", word, row["name"], b if a != b and a.translate(PLAIN) == b.translate(PLAIN) else None


MARKS = "\u064b-\u0652\u0670"
SEVERAL = re.compile(f"\\S*(?:[\u064b-\u0650\u0652]{{2}}|{SHADDA}[{MARKS}]?{SHADDA}|\u0627\u0652(?=[\u0621-\u064a]))\\S*")
# jalāʾ and jilāʾ are both read; the rest is the Quran's own spelling, whose letters lean on the word before.
BOTH_READ = "وَجَلَاءَ إِلَهِ وَعَدتَّنَا لِيُسَلِّم".split()


def marks(word):
    """[(letter, its marks)], less what the books write in two ways: the sukoon, the carriers of a long vowel, the dagger."""
    word = re.sub("[\u0640\u0652\u06e1]", "", word).replace("\u0670", "\u064e")
    return [(letter, "".join(sorted(own))) for letter, own in re.findall(f"([\u0621-\u064a\u0671])([{MARKS}]*)", word)]


def same_marks(ours, theirs):
    """Whether two spellings of one word can be the same reading; the last letter of ours may be paused on."""
    if len(ours) != len(theirs):
        return True
    for at, ((letter, mine), (_, other)) in enumerate(zip(ours, theirs)):
        carrier = letter in "اٱ" or letter in "لوي" and not (mine and other)
        paused = at == len(ours) - 1 and not mine.replace(SHADDA, "")
        if at == 0:
            mine, other = mine.replace(SHADDA, ""), other.replace(SHADDA, "")      # joined to the word before (مِّن)
        if mine != other and not carrier and not paused:
            return False
    return True


def duas():
    import collections
    import reblock_packs as BLOCKS
    word = re.compile(f"[\u0621-\u064a\u0671][\u0621-\u064a\u0671{MARKS}\u0640\u06e1]*")

    def phrases(text):
        words = word.findall(text)
        plain = [re.sub("[إأآٱ]", "ا", "".join(letter for letter, _ in marks(w))).replace("ى", "ي") for w in words]
        return [(w, (before, own, after)) for w, before, own, after in zip(words, ["", *plain], plain, [*plain[1:], ""])]

    books = collections.defaultdict(collections.Counter)
    for path in sorted((PACKS.DATA / "Hadith").glob("*.hpk")):
        if path.stem != "hisn_almuslim":                    # the same book, with the same slips
            for arabic_text, *_ in BLOCKS.Hpk(path.read_bytes()).text_rows():
                for said, phrase in phrases(bytes(arabic_text).decode("utf-8")):
                    books[phrase][said] += 1
    for entry in PACKS.read_json(PACKS.DATA / "Islam/HisnDuas.json.xz")["entries"]:
        # An ayah it quotes is spelled as the mushaf spells it (hisn_quran_words.py); the hadith books are not.
        for said, phrase in phrases(entry.get("typed", entry["arabic"])):
            known = books.get(phrase)
            if known:
                agrees = marks(said) in map(marks, BOTH_READ) or phrase[1][:1] == "ل" or any(same_marks(marks(said), marks(other)) for other in known)
                yield f"dua {entry['number']}", said, " ".join(phrase), None if agrees else known.most_common(1)[0][0]
        for slip in SEVERAL.findall(entry["arabic"]):
            if not slip.endswith("واْ"):
                yield f"dua {entry['number']}", slip, "itself", "one mark"
    for ayah, rows in PACKS.read_json(PACKS.DATA / "Quran/QiraatVariants.json.xz")["ayahs"].items():
        for reading in (reading for row in rows for reading in row["readings"]):
            # In the mushaf an alif with a round sukoon is a letter that is not read (تَاْيۡـَٔسُواْ, مِاْئَةٖ), not a slip.
            for slip in SEVERAL.findall(reading["t"].replace("\u0627\u0652", "\u0627")):
                yield f"qiraat {ayah}", slip, "itself", "one mark"


def main(arguments):
    root = pathlib.Path(arguments[0]) if arguments else HERE.parent
    looked = wrong = 0
    for where, word, beside, right in [*articles(root), *narrators(), *duas()]:
        looked += 1
        if right:
            wrong += 1
            print(f"{where}: {word} beside {beside} (the Arabic reads {right})")
    print(f"{looked:,} words compared with their Arabic, {wrong} disagree")
    return 1 if wrong else 0


if __name__ == "__main__":
    raise SystemExit(main(sys.argv[1:]))
