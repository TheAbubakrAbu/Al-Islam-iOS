#!/usr/bin/env python3
"""Write the ayahs the tafsirs quote as the mushaf writes them.

Five of the six tafsirs quote the Quran in Arabic, about 100,000 times, and none of them spells it as the mushaf does.
The three Arabic ones have the ordinary spelling (آمَنُوا, مِنْهُمْ). The English Ibn Kathir comes from an old font whose
small alif was lost: الرَّحْمَـنِ, السَّمَـوَتِ, الاٌّرْضِ. Maarif ul-Quran has a break inside every word with a ر. The app draws
them under the same ayah in the mushaf's own spelling, so they are written from the app's own Quran text, as the ayahs in
Hisn al-Muslim are (hisn_quran_words.py; Docs/Quran/Quran Spelling and Letter Colors.md, section 2).

NOTHING IS GUESSED. A quote takes the mushaf's words only where every one of its words is that word:
- letter for letter, long alifs and hamzas with them, and no vowel, shaddah or sukoon it has says otherwise;
- where the ten readings differ over a word (QiraatVariants), the quote has to have the vowels that say which one it is.
  A tafsir quotes the other readings to discuss them (مَلِكِ beside مَٰلِكِ), and those stay as the scholar wrote them;
- where the scholar is telling how a word is read (READING), every word of the quote is held to that;
- the ayahs of the passage are asked first, then the rest of the Quran, where two places must not disagree.
A quote with one word that is not the mushaf's (a slip, a reading, the scholar's own words between) is left whole.

What counts as a quote: in the Arabic tafsirs what stands in ﴿ ﴾, or { } in as-Saadi. In the English ones a run of
Arabic of three words or more, outside « », which hold the hadiths; and a word or two on a line of their own, if the
passage's own ayahs have them. Every other character stays where it is, but the commas and question marks inside a
quote go, since the mushaf has none.

Before that, in the English Ibn Kathir, the stroke that stands for a lost small alif gets it back wherever the Quran has that
very word (هَـذَا, in a hadith too), and in Maarif the break after a ر goes.

In the Arabic Ibn Kathir and al-Tabari the modern editors' notes stand in [[ ]] wherever they fall, 619 times between the
words of an ayah. They are lifted out first and put back where they stood.

The Arabic surah introductions (Ibn Ashur, surahinfos.qpk) are done with them, and so are the ayahs that the Hadith
Encyclopedia quotes in Arabic (HadeethEnc.henc; changed with permission, Abu, 2026-12-26). It has them in { }, which
become ﴿ ﴾ round an ayah that is found, and stay round anything else.

The packs come from another repo (Tafsir-Corpus), so run this again after a new one. It is idempotent.

    python3 Scripts/tafsir_quran_words.py [--check | --report folder] [slug ...]
"""
import hashlib
import json
import lzma
import re
import struct
import subprocess
import sys
import tempfile
from collections import Counter, defaultdict
from concurrent.futures import ProcessPoolExecutor
from functools import lru_cache
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "Scripts"))
import reblock_packs as rp  # noqa: E402
from askai_packs import AYAH_COUNTS  # noqa: E402
from dotless_yaa import dotting  # noqa: E402

TAFSIR = ROOT / "Resources/Data/Tafsir"
MANIFEST = TAFSIR / "manifest.json"
QUOTES = {
    "ar-tafsir-ibn-kathir": re.compile("﴿([^﴿﴾]*)﴾"),
    "ar-tafsir-al-tabari": re.compile("﴿([^﴿﴾]*)﴾"),
    "ar-tafsir-as-saadi": re.compile(r"\{([^{}]*)\}"),
    "en-tafsir-ibn-kathir": None,
    "en-tafsir-maarif-ul-quran": None,
}
# The Arabic surah introductions (Ibn Ashur) quote it too, with no vowels at all: Resources/Data/Quran/surahinfos.qpk.
INFO = "surahinfos"
INFO_PACK = ROOT / "Resources/Data/Quran/surahinfos.qpk"
QUOTES[INFO] = re.compile("[﴿{]([^﴿﴾{}]*)[﴾}]")
# The Hadith Encyclopedia, and the fields of a narration that are its Arabic prose (build_hadeethenc_pack.py, FULL_FIELDS).
HENC = "hadeethenc"
QUOTES[HENC] = QUOTES[INFO]
HENC_FIELDS = range(2, 7)
# It has as many ayahs in ( ), « » or quotation marks. Those are taken where the words beside them say that it is an ayah.
HENC_LOOSE = re.compile(r"\(([^(){}﴿﴾]{8,})\)|«([^«»{}﴿﴾]{8,})»|“([^“”{}﴿﴾]{8,})”|\"([^\"{}﴿﴾\n]{8,})\"")
HENC_AYAH = re.compile("تعالى|عز ?وجل|سبحانه|الآية|آية|نزل|يقرأ|قرأ|فقرأ|تلا|قوله|قول الله|قال الله|القرآن|سورة|القراءة|السورة")
# Words of the Quran that are said in every prayer and conversation.
HENC_SAID = {"لا إله إلا الله", "لا إله إلا أنت", "إن شاء الله", "في سبيل الله", "بسم الله الرحمن الرحيم", "اللهم فاطر السماوات والأرض", "رب العرش الكريم",
             "إنا لله وإنا إليه راجعون", "كفى بالله شهيدا", "الحمد لله", "سبحان الله", "في الجنة", "من الدنيا", "في معروف", "ما أظن", "الذي سخر",
             "وإليك المصير", "وجهت وجهي للذي فطر السماوات والأرض", "حنيفا وما أنا من المشركين"}
# The quotes with a slip of the typing in them, or with too few words to say where they stand: the ayah, and the words as they should be
# where the slip has to go first. (31:34 as al-Bukhari's narrators read it and 14:37 as they tell it are no slips, and stay.)
HENC_PLACES = {
    "يدعون ربهم": ("32:16", None),
    "لا يؤاخذكم الله باللغو في أيمانكم": ("5:89", None),
    "ومن لم يحكم بما أنزل الله فأولئك هم الكافرون": ("5:44", "ومن لم يحكم بما أنزل الله فأولئك هم الكافرون"),
    "ومن لم يحكم بما أنزل الله فأولئك هم الفاسقون": ("5:47", "ومن لم يحكم بما أنزل الله فأولئك هم الفاسقون"),
    "ولهم عذاب أليم": ("3:77", None),
    "لن تنالوا البر حتى تنفقوا مما تحبون": ("3:92", "لن تنالوا البر حتى تنفقوا مما تحبون"),
    "فمن كان منكم مريضا أو به أذى من رأسه ففدية من صيام أو صدقة أو نسك": ("2:196", "فمن كان منكم مريضا أو به أذى من رأسه ففدية من صيام أو صدقة أو نسك"),
    "فمن كان منكم مريضا": ("2:196", "فمن كان منكم مريضا"),
    "فإن تبتم فلكم رؤوس أموالكم لا تظلمون ولا تظلمون": ("2:279", "وإن تبتم فلكم رؤوس أموالكم لا تظلمون ولا تظلمون"),
    "وما كان لبشر أن يكلمه الله إلا وحيا أو من وراء حجاب أو يرسل رسولا فيوحي بإذنه ما يشاء إنه علي حكيم":
        ("42:51", "وما كان لبشر أن يكلمه الله إلا وحيا أو من وراء حجاب أو يرسل رسولا فيوحي بإذنه ما يشاء إنه علي حكيم"),
    "قل لا يعلم من في السماوات والأرض الغيب إلا الله": ("27:65", "قل لا يعلم من في السماوات والأرض الغيب إلا الله"),
    "أم خلقوا من غير شيء أم هم الخالقون، أم خلقوا السموات والأرض بل لا يوقنون، أم عندهم خزائن ربك أم هم المسيطرون":
        ("52:35", "أم خلقوا من غير شيء أم هم الخالقون، أم خلقوا السموات والأرض بل لا يوقنون، أم عندهم خزائن ربك أم هم المصيطرون"),
    "وما ینطق عن ٱلهوى * إن هو إلا وحی یوحى": ("53:3", "وما ينطق عن الهوى * إن هو إلا وحي يوحى"),
    "الرحمن الرحيم": ("1:3", None),
    "لله ما في السماوات وما في الأرض": ("2:284", None),
    "ما كسبت": ("2:286", None),
    "إن الله عليم خبير": ("49:13", None),
    "يا أيها الرسل كلوا من الطيبات واعملوا صالحا": ("23:51", "يا أيها الرسل كلوا من الطيبات واعملوا صالحا"),
}

FATHATAN, DAMMATAN, KASRATAN, FATHA, DAMMA, KASRA, SHADDAH, SUKOON = "\u064B\u064C\u064D\u064E\u064F\u0650\u0651\u0652"
VOWELS = set(FATHATAN + DAMMATAN + KASRATAN + FATHA + DAMMA + KASRA)
DAGGER, MADDA, HAMZA_UP, HAMZA_DOWN, TATWEEL, WASL = "\u0670", "\u0653", "\u0654", "\u0655", "\u0640", "\u0671"
OPEN_TANWEEN = {"\u0657": FATHATAN, "\u065E": DAMMATAN, "\u0656": KASRATAN, "\u08F0": FATHATAN, "\u08F1": DAMMATAN, "\u08F2": KASRATAN}
PAUSES = "\u06D6\u06D7\u06D8\u06D9\u06DA\u06DB\u06DC"
MARK = "\u064B-\u065F\u0670\u06D6-\u06DC\u06DF-\u06E8\u06EA-\u06ED\u08D3-\u08FF"
WORD = re.compile(f"[\u0621-\u064A\u066E-\u06D3\u06D5\u06FA-\u06FF{MARK}\u200C]*[\u0621-\u064A\u0671][\u0621-\u064A\u066E-\u06D3\u06D5\u06FA-\u06FF{MARK}\u200C]*")
RUN = re.compile("[\u0600-\u06FF\u08A0-\u08FF\u200C][\u0600-\u06FF\u08A0-\u08FF\u200C .*]*(?:﴿[0-9]+﴾[\u0600-\u06FF\u08A0-\u08FF\u200C .*]*)*")

MARKS = re.compile(f"[{MARK}\u0640]")
# The scholar is telling how a word is read. What he does not write there must not be filled in from Hafs.
READING = re.compile("قرأ|قراء|قرا |قرئ|قرءوا|يقرأ|يقرؤ|نقرأ|تقرأ|القرأة|بضم|بفتح|بكسر|بتشديد|بتخفيف|بتسكين|بإسكان|بالياء|بالتاء|بالنون|بالألف|بغير ألف|بالتشديد|"
                     "بالتخفيف|بالرفع|بالنصب|بالخفض|بالجر|بالضم|بالفتح|بالكسر|رفعا|نصبا|خفضا|بالهمز|بغير همز|بلا همز")

# The words everyday spelling writes without the alif the mushaf sets over them. Any other word without it is another word.
WITHOUT_ALIF = {
    "الله", "لله", "الرحمن", "رحمن", "للرحمن", "بالرحمن", "هذا", "هذه", "هذان", "هذين", "هؤلاء", "ذلك", "ذلكم", "ذلكما", "ذلكن", "كذلك", "أولئك", "أولئكم",
    "لكن", "لكنا", "لكنه", "لكنهم", "لكني", "لكنكم", "إله", "إلها", "إلهكم", "إلهنا", "إلهك", "إلهه", "الإله", "إلهين", "السموات", "سموات", "إسحق",
    "إبرهيم", "ههنا", "هكذا", "طه", "يس", "إلهي", "إلهان", "إلههم",
}


def units(word, old_font=False):
    """A word as its letters, each with what is written on it: (letter, vowel, doubled, silent, optional). Hamzas are one letter,
    a small alif, waw or yaa is an optional one, and what tells the mushaf's writing from another's is gone.

    `old_font`: the English Ibn Kathir's, where a stroke after a fatha is a lost small alif, a stroke with a vowel a lost
    hamza, and an alif with a shaddah and a dammatan is أ, whatever its vowel was."""
    word = word.replace("\u200C", "")
    # جَآءَ and مَآ have the madd sign over their alif; every other آ is a hamza and an alif.
    word = re.sub(f"(?<={FATHA})\u0622(?=[ءأإؤئ]|[\u0621-\u064A][{FATHA}{DAMMA}{KASRA}]?{SHADDAH}|$)", "ا", word).replace("\u0622", "\u0621\u0627")
    # A tanween before a ب, as the mushaf sets it: قَسۡوَرَةِۭ, حِلُّۢ, خَيۡرَۢا.
    for vowel, small, tanween in ((FATHA, "\u06E2", FATHATAN), (DAMMA, "\u06E2", DAMMATAN), (KASRA, "\u06ED", KASRATAN)):
        word = word.replace(vowel + small, tanween)
    if old_font:
        word = re.sub("ا(?:ّ\u064C?|\u064C\u0651)(?=[\u0621-\u064A])", "\u0621?", word)
        word = re.sub(f"\u0640(?=[{FATHA}{DAMMA}{KASRA}])", "\u0621", word)
        word = re.sub(f"(?<={FATHA})و(?=ة)", "ا", word)
        word = re.sub(f"({FATHA}{SHADDAH}?|{SHADDAH}{FATHA})\u0640(?=[\u0621-\u064A])", "\\1ا", word)
    out = []
    i, n = 0, len(word)
    while i < n:
        c = word[i]
        j = i + 1
        while j < n and (word[j] in "?" + SHADDAH + SUKOON + DAGGER + MADDA + HAMZA_UP + HAMZA_DOWN or word[j] in VOWELS or word[j] in OPEN_TANWEEN
                         or "\u06D6" <= word[j] <= "\u06ED"):
            j += 1
        marks, i = word[i + 1:j], j
        seats = HAMZA_UP in marks or HAMZA_DOWN in marks
        small = [m for m in marks if m in (DAGGER, "\u06E5", "\u06E6", "\u06E7")]
        vowels = [OPEN_TANWEEN.get(m, m) for m in marks if m in VOWELS or m in OPEN_TANWEEN]
        doubled, silent = SHADDAH in marks, SUKOON in marks or "\u06E1" in marks
        vowel = vowels[0] if vowels else "*" if "?" in marks else None
        if len(set(vowels)) > 1 and not seats:
            vowel = "?"
        if c == TATWEEL:
            if not seats and "\u06E7" in small and vowels:
                # يُحۡـِۧيَ: the yaa that is only set small, with its vowel.
                out.append(("ي", vowel, doubled, False, False))
                continue
            if not seats and not small:
                if vowel and out and out[-1][1] is None:
                    # كـَلَّا: the stroke only carries the vowel of the letter before it.
                    out[-1] = (out[-1][0], vowel, *out[-1][2:])
                continue
            letter = "ء" if seats else None
        elif c in "أإؤئء":
            letter = "ء"
        elif c in "ٱى":
            letter = "ا"
        elif c in "\u06E5\u06E6\u06E7":
            out.append(("و" if c == "\u06E5" else "ي", None, False, False, True))
            continue
        elif not ("\u0621" <= c <= "\u064A"):
            return None
        else:
            letter = c
        if c == "أ" and MADDA in marks and not vowels:
            # ٱلۡأٓخِرَةِ
            out += [("ء", FATHA, doubled, False, False), ("ا", None, False, False, False)]
            continue
        if letter == "ي" and HAMZA_DOWN in marks:
            # وَرَآيِٕ حِجَابٍ, ٱمۡرِيٕٖ: the yaa is only the seat of the hamza (وراء, امرئ).
            letter = "ء"
        if seats and letter != "ء":
            # A hamza that floats behind its letter (ٱلۡأَفِۡٔدَةِ): the vowel before it is the letter's.
            at = min(marks.index(h) for h in (HAMZA_UP, HAMZA_DOWN) if h in marks)
            own = [OPEN_TANWEEN.get(m, m) for m in marks[:at] if m in VOWELS or m in OPEN_TANWEEN]
            after = [OPEN_TANWEEN.get(m, m) for m in marks[at:] if m in VOWELS or m in OPEN_TANWEEN]
            if letter == "ا" and not own:
                letter, vowel = "ء", (after or [None])[0]
            else:
                out.append((letter, own[0] if own else None, doubled, silent, False))
                out.append(("ء", after[0] if after else None, False, False, False))
                if DAGGER in small:
                    out.append(("ا", None, False, False, True))
                continue
        if letter in ("و", "ا") and DAGGER in small and not vowels and not doubled:
            # ٱلصَّلَوٰةَ, مُوسَىٰ: the letter is only the seat of the alif.
            out.append(("ا", None, False, False, False))
            continue
        if letter == "ا" and out:
            if silent:
                # كَفَرُواْ, أُوْلُواْ, يَبۡدَؤُاْ: written and not read, and everyday spelling leaves some of them out.
                out.append(("ا", None, False, False, True))
                continue
            if vowel in (FATHA, FATHATAN) and out[-1][1] is None:
                # لاَ, كِتَاباً, هُدىً: the vowel typed after the alif is the letter's before it.
                before = out.pop()
                out.append((before[0], vowel, before[2] or doubled, before[3], before[4]))
                vowel, doubled = None, False
            elif vowel in (FATHA, FATHATAN) and out[-1][1] == vowel:
                vowel, doubled = None, False
        if letter:
            if letter == "ل" and len(out) > 1 and out[-1][:2] == ("ل", None) and out[-2][0] == "ا":
                # ٱلَّيۡلِ has one laam where everyday spelling has two (اللَّيْلِ).
                out.pop()
                doubled = True
            out.append((letter, vowel, doubled, silent and not vowels, False))
        for m in small:
            out.append(("ا" if m == DAGGER else "و" if m == "\u06E5" else "ي", None, False, False, True))
    return tuple(out)


def key(parts):
    """What every spelling of a word has: its letters but the alifs, the hamzas, the waws and the yaas."""
    return "".join("ت" if p[0] == "ة" else p[0] for p in parts if p[0] not in "اءوي") or "-"


@lru_cache(maxsize=None)
def agrees(quote, mushaf, decided, old_font):
    """Whether the quoted word is the mushaf's. `decided`: the readings differ here, so the quote has to say which one it is."""
    last, may_lack_alif = len(mushaf) - 1, bare_alif("".join(p[0] for p in quote)) or (old_font and not decided)

    @lru_cache(maxsize=None)
    def walk(i, j):
        if j > last:
            return i == len(quote)
        letter, vowel, doubled, silent, optional = mushaf[j]
        if i < len(quote):
            mine = quote[i]
            same = mine[0] == letter or (mine[0] == "ة" and letter == "ت" and j == last)
            if not same and mine[0] == "ا" and letter == "ء" and not decided:
                same = mine[1] is None or mine[1] == vowel
            if same and marks_agree(mine, mushaf[j], j) and walk(i + 1, j + 1):
                return True
            if mine[4] and walk(i + 1, j):
                return True
        if optional and (letter != "ا" or optional == "either" or may_lack_alif or (j and mushaf[j - 1][0] in "وء")) and walk(i, j + 1):
            return True
        return False

    def marks_agree(mine, theirs, j):
        letter, vowel, doubled, silent, _ = theirs
        if mine[1] == "?" or (mine[1] not in (None, "*") and mine[1] != vowel and not (letter == "ا" and j == 0 and not decided)):
            return False
        if mine[3] and vowel is not None:
            return False
        if mine[2] and not doubled:
            return False
        # The first letter is doubled by the word before it (مِن رَّبِّهِمۡ): the mushaf writes that, others do not.
        if doubled and not mine[2] and j and decided:
            return False
        if decided and 0 < j < last and letter not in "اوي" and mine[1] is None and not mine[3] and vowel is not None:
            return vowel == FATHA and mushaf[j + 1][0] == "ا"
        return True

    return walk(0, 0)


BARE = {re.sub("[أإؤئء]", "ء", w).replace("ى", "ا").replace("اللـ", "ال") for w in WITHOUT_ALIF} | {"اله"}


def bare_alif(letters):
    for _ in range(4):
        if letters in BARE:
            return True
        if not letters or letters[0] not in "وفبلكء":
            return False
        letters = letters[1:]
    return False


class Mushaf:
    """The app's own Hafs text, word by word, and where the ten readings differ."""

    def __init__(self):
        folder = tempfile.mkdtemp(prefix="quran-texts-")
        source = (ROOT / "Scripts/audit_quran_font_coverage.py").read_text().split("# ----------", 1)[0]
        source = source.replace("pathlib.Path(tempfile.mkdtemp(prefix='quran-texts-'))", f"pathlib.Path({folder!r})")
        source = source.replace("pathlib.Path(__file__).resolve().parent.parent", f"pathlib.Path({str(ROOT)!r})")
        source = source.replace("print(", "(lambda *a, **k: None)(")
        exec(compile(source, "audit_quran_font_coverage.py", "exec"), {"__name__": "decode"})
        texts = list(json.loads((Path(folder) / "Hafs.json").read_text()).values())
        assert sum(AYAH_COUNTS) == len(texts) == 6236
        variants = json.loads(lzma.decompress((ROOT / "Resources/Data/Quran/QiraatVariants.json.xz").read_bytes()))["ayahs"]
        differs = {(ayah, t) for rows in variants.values() for row in rows for ayah, first, last in row["seg"] for t in range(first, last + 1)}
        self.words, self.units, self.differs, self.ayah = [], [], [], []
        self.range = {}
        at = 0
        for surah, count in enumerate(AYAH_COUNTS, 1):
            for ayah in range(1, count + 1):
                start = len(self.words)
                for t, word in enumerate(texts[at].split()):
                    word = word.replace("\u06DE", "").replace("\u06E9", "")
                    parts = units(word.translate({ord(p): None for p in PAUSES})) if word else None
                    if parts and re.match("[فو]\u064Eس\u06E1\u0640[\u064E\u0654]{2}", word):
                        # فَسۡـَٔلُوٓاْ: everyday spelling has an alif there (فاسألوا).
                        parts = (parts[0], ("ا", None, False, False, "either"), *parts[1:])
                    if not parts:
                        continue
                    self.words.append(word)
                    self.units.append(parts)
                    self.differs.append((f"{surah}:{ayah}", t) in differs)
                    self.ayah.append((surah, ayah))
                self.range[surah, ayah] = (start, len(self.words))
                at += 1
            # A quote does not run on from one surah into the next.
            for column, value in ((self.words, ""), (self.units, ()), (self.differs, False), (self.ayah, None)):
                column.append(value)
        self.keys = [key(p) if p else "\n" for p in self.units]
        self.places = defaultdict(list)
        for i, k in enumerate(self.keys):
            self.places[k].append(i)
        self.text = " " + " ".join(self.words) + " "
        self.known = {}
        for word, parts in zip(self.words, self.units):
            self.known.setdefault("".join(p[0] for p in parts), word)


    def has(self, words):
        """Whether these are the mushaf's words already, sign for sign. A quote may stop before a pause sign."""
        at = self.text.find(" " + words)
        while at >= 0:
            if self.text[at + 1 + len(words)] in " " + PAUSES:
                return True
            at = self.text.find(" " + words, at + 1)
        return False


def bare(text):
    """A quote's letters alone, to look it up by."""
    return MARKS.sub("", text).replace("\u200C", "").replace("…", "").replace("...", "").strip(" .")


def tokens(text, old_font=False):
    """The words of a quote: (start, end, units). يَا أَيُّهَا is one word in the mushaf, and so is هَا أَنْتُمْ."""
    out = []
    for m in WORD.finditer(text):
        parts = units(dotting(m.group()), old_font)
        if parts is None:
            return None
        if out and out[-1][3] in VOCATIVE and not text[out[-1][1]:m.start()].strip(" "):
            start, _, before, _ = out.pop()
            out.append((start, m.end(), before + parts, ""))
        else:
            out.append((m.start(), m.end(), parts, "".join(p[0] for p in parts)))
    return [(s, e, p) for s, e, p, _ in out]


VOCATIVE = {"يا", "ويا", "ها"}


def matched(words, mushaf, passage, old_font, discussed, near=False):
    """Where the mushaf has `words`, or None: in the passage's own ayahs, else in the one place, or the places that agree.
    `discussed` None: a text that quotes Hafs alone, so a word the readings differ over needs no vowels to be Hafs's."""
    n = len(words)
    keys = [key(w[2]) for w in words]

    def stands(start):
        return mushaf.keys[start:start + n] == keys and all(
            agrees(w[2], mushaf.units[start + i], discussed is not None and (discussed or mushaf.differs[start + i]), old_font) for i, w in enumerate(words))

    found = [s for a, b in passage for s in range(a, b - n + 1) if stands(s)]
    if not found and not near:
        # The rarest word says where to look.
        pivot = min(range(n), key=lambda i: len(mushaf.places.get(keys[i], ())))
        if n == 1 and len(mushaf.places.get(keys[0], ())) > 400:
            return None
        found = [at - pivot for at in mushaf.places.get(keys[pivot], ()) if at >= pivot and stands(at - pivot)]
    if not found or len({plain(mushaf.words[s:s + n]) for s in found}) > 1:
        return None
    return found[0]


def plain(words):
    """Words without what only their place in the ayah gives them: the pause signs, and the form of a last tanween."""
    text = " ".join(words).translate({ord(p): None for p in PAUSES})
    return re.sub("[\u06E2\u06ED]", "", text.translate({ord(k): v for k, v in OPEN_TANWEEN.items()})).rstrip(MADDA)


def respelled(quote, mushaf, passage, least=1, old_font=False, discussed=False, near=False):
    """`quote` with the mushaf's words, or None."""
    if mushaf.has(" ".join(WORD.findall(quote))):
        return quote
    words = tokens(quote, old_font)
    if not words or len(words) < least:
        return None
    start = matched(words, mushaf, passage, old_font, discussed, near)
    if start is None:
        return None
    n, out, at = len(words), [], 0
    for i, (s, e, _) in enumerate(words):
        gap = quote[at:s]
        if i:
            gap = re.sub(" *[،؛؟] *", " ", gap)
        word = mushaf.words[start + i]
        ends = start + i + 1 >= len(mushaf.words) or mushaf.ayah[start + i] != mushaf.ayah[start + i + 1]
        if i == n - 1 and not ends:
            # The quote stops inside its ayah: a pause sign there would tell of words that do not follow.
            word = word.rstrip(PAUSES)
        out += [gap, word]
        at = e
    return "".join(out) + quote[at:]


NOTE_EDGE = re.compile(r"\[\[|\]\]")
HELD = "\uE000"


def lifted(text):
    """`text` with HELD where each editor's note [[...]] stood, and the notes. A note inside a note belongs to it."""
    if "[[" not in text:
        return text, []
    out, notes, at, start, depth = [], [], 0, 0, 0
    for m in NOTE_EDGE.finditer(text):
        if m.group() == "[[":
            if not depth:
                start = m.start()
            depth += 1
        elif depth:
            depth -= 1
            if not depth:
                out += [text[at:start], HELD]
                notes.append(text[start:m.end()])
                at = m.end()
    return "".join(out) + text[at:], notes


class Rewriter:
    def __init__(self, slug, mushaf):
        self.slug, self.mushaf, self.pattern = slug, mushaf, QUOTES[slug]
        self.counts, self.left, self.done = Counter(), Counter(), {}
        self.cache = {}
        self.old_font = slug == "en-tafsir-ibn-kathir"

    def quote(self, text, passage, least=1, discussed=False, near=False):
        if not WORD.search(text):
            return text
        k = (text, tuple(passage), discussed, near)
        if k not in self.cache:
            self.cache[k] = respelled(text, self.mushaf, passage, least, self.old_font, discussed, near)
        new = self.cache[k]
        self.counts["quotes"] += 1
        if new is None:
            self.left[text] += 1
            return text
        self.counts["matched"] += 1
        if new != text:
            self.counts["changed"] += 1
            self.done.setdefault(text, new)
        return new

    def __call__(self, text, passage):
        if self.pattern:
            text, notes = lifted(text)
            held = iter(notes)

            def one(m):
                around = MARKS.sub("", text[max(0, m.start() - 160):m.start()])[-70:] + " " + MARKS.sub("", text[m.end():m.end() + 120])[:50]
                if self.slug == HENC:
                    new = self.henc_quote(m.group(1))
                    return f"﴿{new}﴾" if new else m.group()
                new = self.quote(m.group(1), passage, 1, bool(READING.search(around)))
                return m.group()[0] + new + m.group()[-1]

            def loose(m):
                quote = next(g for g in m.groups() if g)
                near = MARKS.sub("", text[max(0, m.start() - 90):m.start()])[-45:] + " " + MARKS.sub("", text[m.end():m.end() + 30])[:14]
                words = WORD.findall(quote)
                if len(words) < 2 or bare(quote) in HENC_SAID or not (HENC_AYAH.search(near) or len(words) > 5):
                    return m.group()
                new = self.henc_quote(quote, sure=False)
                return f"﴿{new}﴾" if new else m.group()

            if self.slug == HENC:
                text = HENC_LOOSE.sub(loose, text)
            return re.sub(HELD, lambda _: self.note(next(held), passage), self.pattern.sub(one, text))
        if self.old_font:
            text = re.sub("ا(?:ّ\u064C?|\u064C\u0651)(?=[\u0621-\u064A])", "أ", text)
            text = WORD.sub(self.small_alif, text)
        else:
            # ر never joins the letter after it: the break is not seen, and a search does not get past it.
            text = re.sub(f"(ر[{MARK}]*)\u200C", r"\1", text)
        out, at = [], 0
        for m in RUN.finditer(text):
            run = m.group()
            inside = text.rfind("«", 0, m.start()) > text.rfind("»", 0, m.start())
            count = len(WORD.findall(run))
            if not inside and count >= 3:
                run = self.quote(run, passage, 3)
            elif not inside and count and not text[text.rfind("\n", 0, m.start()) + 1:m.start()].strip() and not text[m.end():].split("\n", 1)[0].strip():
                # A word or two on a line of their own: the ayah being explained, or nothing we can be sure of.
                run = self.quote(run, passage, near=True)
            out += [text[at:m.start()], run]
            at = m.end()
        return "".join(out) + text[at:]

    def henc_quote(self, text, sure=True):
        """A quote of the encyclopedia's in the mushaf's words, or None. It quotes Hafs, so no word needs vowels to be found.
        Not `sure`: it may be a hadith's words or anyone's, and is no miss where the Quran does not have them."""
        place, words = HENC_PLACES.get(bare(text), (None, None))
        new = None
        if place:
            first = self.mushaf.range[tuple(map(int, place.split(":")))][0]
            new = respelled(words or text, self.mushaf, [(first, first + 60)], discussed=None, near=True)
        if new is None and WORD.search(text):
            new = respelled(text, self.mushaf, [], discussed=None)
        if new is None and not sure:
            return None
        self.counts["quotes"] += 1
        if new is None:
            self.left[text] += 1
            return None
        self.counts["matched"] += 1
        self.counts["loose"] += not sure
        if new != text:
            self.counts["changed"] += 1
            self.done.setdefault(text if sure else "~" + text, new)
        return new.strip()

    def note(self, note, passage):
        return "[[" + self(note[2:-2], passage) + "]]" if "﴿" in note else note

    def small_alif(self, m):
        word = m.group()
        lost = re.sub(f"({FATHA}{SHADDAH}?)\u0640(?=[\u0621-\u064A])", "\\1\u0640\u0670", word)
        if lost == word:
            return word
        parts = units(lost)
        known = parts and self.mushaf.known.get("".join(p[0] for p in parts))
        if not known:
            self.counts["strokes left"] += 1
            return word
        self.counts["small alifs"] += 1
        return lost


MUSHAF = None


def block_job(job):
    """One block of one pack: its new records, and what was matched and left in it."""
    global MUSHAF
    slug, number = job
    mushaf = MUSHAF = MUSHAF or Mushaf()
    pack = rp.Tpk((TAFSIR / f"{slug}.tpk").read_bytes())
    index = lzma.decompress(pack.index_blob)
    cursor = rp.Cursor(index)
    cursor.string(), cursor.string()
    ayahs = defaultdict(list)
    for _ in range(cursor.u32()):
        surah, ayah, passage, _start, _end = struct.unpack_from("<HHIHH", index, cursor.p)
        cursor.p += 12
        start, end = mushaf.range[surah, ayah]
        if ayahs[passage] and ayahs[passage][-1][1] == start:
            start = ayahs[passage].pop()[0]
        ayahs[passage].append((start, end))
    writer, block = Rewriter(slug, mushaf), pack.blocks[number]
    c, raw, slot = rp.Cursor(block["raw"]), bytearray(), 0
    while c.remaining >= 5:
        before = c.p
        if c.u8() & 1:
            c.string()
        head = c.p
        text = c.string().decode("utf-8")
        new = writer(text, ayahs[block["first"] + slot]).encode("utf-8")
        raw += block["raw"][before:head] + struct.pack("<I", len(new)) + new
        slot += 1
    raw += block["raw"][c.p:]
    return slug, number, bytes(raw), writer.counts, writer.left, writer.done


def pack_job(job):
    """The pack of `slug` with these blocks. None where it has them already."""
    slug, blocks = job
    pack = rp.Tpk((TAFSIR / f"{slug}.tpk").read_bytes())
    if [b["raw"] for b in pack.blocks] == blocks:
        return slug, None
    for block, raw in zip(pack.blocks, blocks):
        block["raw"] = raw
    return slug, pack.serialize()


def info_pack(report, check):
    """The surah introductions, written the same way; each surah's own ayahs are asked first. True where they were up to date."""
    mushaf, before = Mushaf(), INFO_PACK.read_bytes()
    pack, writer = rp.Qpk(before, INFO), Rewriter(INFO, mushaf)
    old = [block["raw"] for block in pack.blocks]
    cursors, raws = [rp.Cursor(raw) for raw in old], [bytearray() for _ in old]
    for surah, names, block in pack.entries:
        whole = (mushaf.range[surah, 1][0], mushaf.range[surah, AYAH_COUNTS[surah - 1]][1])
        for _ in names:
            new = writer(cursors[block].string().decode("utf-8"), [whole]).encode("utf-8")
            raws[block] += struct.pack("<I", len(new)) + new
    for block, cursor, raw in zip(pack.blocks, cursors, raws):
        assert cursor.remaining == 0
        block["raw"] = bytes(raw)
    print(INFO, dict(writer.counts), flush=True)
    if report:
        (report / f"{INFO}.left.txt").write_text("\n".join(f"{n}\t{t}" for t, n in writer.left.most_common()))
        (report / f"{INFO}.done.txt").write_text("\n".join(f"{a}\t{b}" for a, b in writer.done.items()))
        return True
    if [block["raw"] for block in pack.blocks] == old:
        return True
    if not check:
        data = pack.serialize()
        INFO_PACK.write_bytes(data)
        rp.update_manifest(INFO_PACK, data, len(pack.blocks), json.loads((INFO_PACK.parent / "manifest.json").read_text()).get("blockTargetBytes"))
    return False


def henc_pack(report, check):
    """The Hadith Encyclopedia's Arabic, written the same way. True where it was up to date."""
    import build_hadeethenc_pack as henc

    data, writer = henc.OUT.read_bytes(), Rewriter(HENC, Mushaf())
    head = struct.unpack_from(henc.HEADER, data, 0)
    pos, step, count = struct.calcsize(henc.HEADER), struct.calcsize(henc.BLOCK_ROW), head[5]
    table = [struct.unpack_from(henc.BLOCK_ROW, data, pos + i * step) for i in range(count)]
    start = pos + count * step
    eager, start = data[start:start + head[3]], start + head[3]
    rows, payload, fresh = [], bytearray(), True
    for first, offset, compressed, _raw in table:
        blob = data[start + offset:start + offset + compressed]
        raw = lzma.decompress(blob)
        records = [[writer(field, []) if i in HENC_FIELDS else field for i, field in enumerate(record)] for record in henc.read_table(raw, 0)[0]]
        new = henc.string_table(records)
        if new != raw:
            fresh, blob = False, henc.xz(new)
        rows.append((first, len(payload), len(blob), len(new)))
        payload += blob
    print(HENC, dict(writer.counts), flush=True)
    if report:
        (report / f"{HENC}.left.txt").write_text("\n".join(f"{n}\t{t}" for t, n in writer.left.most_common()))
        (report / f"{HENC}.done.txt").write_text("\n".join(f"{a}\t{b}" for a, b in writer.done.items()))
        return True
    if not fresh and not check:
        henc.OUT.write_bytes(data[:pos] + b"".join(struct.pack(henc.BLOCK_ROW, *row) for row in rows) + eager + bytes(payload))
    return fresh


def main():
    slugs = [s for s in QUOTES if s in sys.argv] or list(QUOTES)
    report = Path(sys.argv[sys.argv.index("--report") + 1]) if "--report" in sys.argv else None
    others = []
    for name, pack in ((INFO, info_pack), (HENC, henc_pack)):
        if name in slugs:
            slugs.remove(name)
            if not pack(report, "--check" in sys.argv):
                others.append(name)
    jobs = [(slug, n) for slug in slugs for n in range(len(rp.Tpk((TAFSIR / f"{slug}.tpk").read_bytes()).blocks))]
    blocks, counts, left, done = defaultdict(dict), defaultdict(Counter), defaultdict(Counter), defaultdict(dict)
    with ProcessPoolExecutor(6) as pool:
        for slug, number, raw, some, missed, made in pool.map(block_job, jobs):
            blocks[slug][number] = raw
            counts[slug] += some
            left[slug] += missed
            done[slug].update(made)
        for slug in slugs:
            print(slug, dict(counts[slug]), flush=True)
            if report:
                (report / f"{slug}.left.txt").write_text("\n".join(f"{n}\t{t}" for t, n in left[slug].most_common()))
                (report / f"{slug}.done.txt").write_text("\n".join(f"{a}\t{b}" for a, b in done[slug].items()))
        if report:
            return
        made = pool.map(pack_job, [(slug, [blocks[slug][n] for n in sorted(blocks[slug])]) for slug in slugs])
        stale = {slug: data for slug, data in made if data}
    if "--check" in sys.argv:
        late = [*stale, *others]
        print("up to date" if not late else f"NOT up to date: {late}")
        sys.exit(1 if late else 0)
    for slug, data in stale.items():
        (TAFSIR / f"{slug}.tpk").write_bytes(data)
    if stale:
        manifest = json.loads(MANIFEST.read_text())
        for entry in manifest["packs"]:
            data = (TAFSIR / entry["file"]).read_bytes()
            entry["sha256"], entry["bytes"] = hashlib.sha256(data).hexdigest(), len(data)
        manifest["totalBytes"] = sum(entry["bytes"] for entry in manifest["packs"])
        MANIFEST.write_text(json.dumps(manifest, ensure_ascii=False, indent=2) + "\n")


if __name__ == "__main__":
    main()
