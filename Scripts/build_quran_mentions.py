#!/usr/bin/env python3
"""Where the Quran speaks of a thing: the ayahs of each surah that hold one of its words, for the figures.

`FigureMentions` (iPhone/Islam/Figures/FigureKindsMore.swift) draws the 114 surahs as a row of columns, each as
tall as the ayahs in it that name one thing. A prophet's columns come from `ProphetFacts`; every other word is
counted here, off the word-by-word lemmas and roots the app ships (Resources/Data/Quran/Morphology.json.xz),
and written to iPhone/Islam/Figures/QuranMentions.swift. Counts are of AYAHS, so an ayah that says a word
twice is one.

    ./Scripts/build_quran_mentions.py            # writes the Swift
    ./Scripts/build_quran_mentions.py --print    # each word: its ayahs, its surahs, the words it matched
"""
import collections
import json
import lzma
import re
import sys
import unicodedata
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from build_quran_vocabulary import uthmani  # noqa: E402

ROOT = Path(__file__).resolve().parent.parent
QURAN = ROOT.parent / "Quran-Tajweed-Engine/sources/Quran.json"
MORPHOLOGY = ROOT / "Resources/Data/Quran/Morphology.json.xz"
OUT = ROOT / "iPhone/Islam/Figures/QuranMentions.swift"

MARKS = re.compile("[\u0610-\u061a\u064b-\u065f\u0670\u06d6-\u06ed\u0640\u08d3-\u08ff]")
FOLD = str.maketrans({"ٱ": "ا", "أ": "ا", "إ": "ا", "آ": "ا", "ى": "ي", "ؤ": "و", "ئ": "ي"})


def bare(word):
    """The letters of a word as they are written, no marks: ٱلصَّلَوٰةَ is الصلوة."""
    return MARKS.sub("", word).translate(FOLD)


# Ayahs whose word is another sense: blessings and synagogues, not the prayer; "a Lord", not riba; "transgressors",
# not the people of ‘Ad; "an hour", not the Hour; ransom, equals and the unjust, not justice; obeying
# those who lead astray, not Allah and His messengers.
APART = {
    "salah": {(2, 157), (9, 99), (9, 103), (22, 40)},
    "riba": {(6, 164)},
    "ad": {(2, 173), (6, 145), (16, 115), (23, 7), (26, 166), (70, 31)},
    "justice": {(2, 48), (2, 123), (6, 1), (6, 70), (6, 150), (27, 60), (72, 14), (72, 15), (82, 7)},
    "obey": {(3, 100), (3, 149), (26, 151), (33, 67)},
    "hour": {(7, 34), (9, 117), (10, 45), (10, 49), (16, 61), (34, 30), (46, 35)},
}

# key: (what it is called in a figure's words, the Arabic, a pattern over the bare letters, or a root)
FRONT = "(?:[وف]?[بلك]?(?:ا?ل)?)"
# The Arabic here is a label, so it follows the app's own rule: every vowel, no sukoon.
WORDS = {
    "salah": ("the prayer", "الصَّلَاة", "ا?" + FRONT + "(?:صلوة|صلوت|صلوات|صلاته|صلاتهم|صلاتك|صلاتي|صلوتك)(?:هم|ك|ه)?"),
    "zakah": ("zakah", "الزَّكَاة", FRONT + "زكوة"),
    "fasting": ("fasting", "الصِّيَام", "root:ص و م"),
    "hajj": ("Hajj", "الحَجّ", "lemma:حَجّ|حِجّ|حَآجّ|حَجَّ"),
    "angels": ("the angels", "المَلَائِكَة", "lemma:مَلَك"),
    "jinn": ("the jinn", "الجِنّ", "lemma:جِنّ|جَآنّ"),
    "satan": ("Satan and the devils", "الشَّيطَان", "lemma:شَيْطَٰن|إِبْلِيس"),
    "paradise": ("the Garden", "الجَنَّة", "lemma:جَنَّة"),
    "hell": ("Jahannam", "جَهَنَّم", "lemma:جَهَنَّم"),
    "lastday": ("the Day of Resurrection", "يَوم القِيَامَة", "lemma:قِيَٰمَة"),
    "hour": ("the Hour", "السَّاعَة", "lemma:سَاعَة"),
    "tawrah": ("the Tawrah", "التَّورَاة", FRONT + "توري?ي?ة"),
    "injil": ("the Injil", "الإِنجِيل", "lemma:إِنجِيل"),
    "zabur": ("the Zabur", "الزَّبُور", FRONT + "زبورا?"),
    "quran": ("the Quran by that name", "القُرآن", "lemma:قُرْءَان"),
    "pharaoh": ("Pharaoh", "فِرعَون", "lemma:فِرْعَوْن"),
    "israel": ("the Children of Isra'il", "بَنُو إِسرَائِيل", FRONT + "اسريل|" + FRONT + "اسراءيل|" + FRONT + "اسرءيل"),
    "sabr": ("patience", "الصَّبر", "root:ص ب ر"),
    "tawbah": ("repentance", "التَّوبَة", "root:ت و ب"),
    "mercy": ("mercy", "الرَّحمَة", "lemma:رَحْمَة"),
    "shukr": ("gratitude", "الشُّكر", "root:ش ك ر"),
    "taqwa": ("taqwa, guarding oneself", "التَّقوَى", "root:و ق ي"),
    "shirk": ("shirk", "الشِّرك", "root:ش ر ك"),
    "kufr": ("disbelief", "الكُفر", "root:ك ف ر"),
    "hypocrites": ("the hypocrites", "المُنَافِقُون", FRONT + "(?:منفقون|منفقين|منفقت|منافقون|منافقين|منافقات)"),
    "riba": ("riba", "الرِّبَا", FRONT + "ربوا?ا?|ربا"),
    "tawakkul": ("relying on Allah", "التَّوَكُّل", "root:و ك ل"),
    "dhikr": ("remembrance", "الذِّكر", "root:ذ ك ر"),
    "knowledge": ("knowing and knowledge", "العِلم", "lemma:عِلْم"),
    "maryam": ("Maryam", "مَريَم", "lemma:مَرْيَم"),
    "nasara": ("the Christians", "النَّصَارَى", FRONT + "(?:نصري|نصارى|نصاري|نصرانيا)"),
    "yahud": ("the Jews", "اليَهُود", FRONT + "(?:يهود|يهوديا)"),
    "peopleofbook": ("the People of the Book", "أَهل الكِتَاب", "pair:اهل الكتب"),
    "istighfar": ("asking forgiveness", "الِاستِغفَار", "root:غ ف ر"),
    "ad": ("the people of ‘Ad", "عَاد", "lemma:عَاد"),
    "thamud": ("Thamud", "ثَمُود", "lemma:ثَمُود"),
    "judgment": ("the Reckoning", "الحِسَاب", "lemma:حِسَاب"),
    "decree": ("measure and decree", "القَدَر", "lemma:قَدَر"),
    "messenger": ("a messenger", "الرَّسُول", "lemma:رَسُول"),
    "soul": ("the ruh", "الرُّوح", "lemma:رُوح"),
    "scales": ("the scale", "المِيزَان", "lemma:مِيزَان"),
    "sujud": ("bowing down and masjids", "السُّجُود", "root:س ج د"),
    "revelation": ("revelation", "الوَحي", "root:و ح ي"),
    "reason": ("using one’s mind", "العَقل وَالفِكر", "root:ع ق ل|ف ك ر"),
    "creation": ("creating", "الخَلق", "root:خ ل ق"),
    "orphans": ("the orphan", "اليَتِيم", "root:ي ت م"),
    "justice": ("justice", "القِسط وَالعَدل", "root:ق س ط|ع د ل"),
    "ummah": ("a community", "الأُمَّة", "lemma:أُمَّة"),
    "light": ("light", "النُّور", "lemma:نُور"),
    "covenant": ("the covenant", "المِيثَاق", FRONT + "(?:ميثق|ميثقا|ميثقه|ميثقكم|ميثقهم)"),
    "obey": ("obeying", "أَطِيعُوا", FRONT + "(?:اطيعوا|يطع|تطيعوا|اطعنا|يطيعون|اطيعون)"),
}


def load():
    data = json.loads(lzma.open(MORPHOLOGY).read())
    return data, json.loads(QURAN.read_text(encoding="utf-8"))


def count(spec, data, quran, seen, apart=()):
    """Ayahs of each surah, by number."""
    out = collections.Counter()
    nfc = lambda text: unicodedata.normalize("NFC", text)  # noqa: E731
    lemmas = {nfc(uthmani(name)) for part in re.findall(r"lemma:([^|]+(?:\|[^|:]+)*)", spec) for name in part.split("|")}
    roots = {name.rstrip(":") for part in re.findall(r"root:(.+)", spec) for name in part.split("|") if not name.endswith(":")}
    pair = re.match(r"pair:(\S+) (\S+)", spec)
    pattern = None if spec.startswith(("lemma:", "root:", "pair:")) else re.compile("(?:" + spec.split("|lemma:")[0] + ")$")
    for surah in quran:
        key = str(surah["id"])
        for index, ayah in enumerate(surah["ayahs"]):
            words = [w for w in ayah["textArabic"].split() if bare(w)]
            hit = False
            if pattern:
                for w in words:
                    if pattern.match(bare(w)):
                        hit = True; seen[bare(w)] += 1
            if pair:
                plain = [bare(w) for w in words]
                for a, b in zip(plain, plain[1:]):
                    if re.fullmatch("[وف]?[يبل]?" + pair[1], a) and b == pair[2]:
                        hit = True; seen[a + " " + b] += 1
                    if re.fullmatch("ي?" + "اهل", a) and b == pair[2]:
                        hit = True
            if lemmas:
                for number in data["l"][key][index]:
                    if number and nfc(data["lemmas"][number - 1][0]) in lemmas:
                        hit = True; seen[data["lemmas"][number - 1][0]] += 1
            if roots:
                for number in data["r"][key][index]:
                    if number and data["roots"][number - 1][0] in roots:
                        hit = True; seen[data["roots"][number - 1][0]] += 1
            if hit and (surah["id"], index + 1) not in apart:
                out[surah["id"]] += 1
    return out


def main():
    data, quran = load()
    rows = []
    for key, (says, arabic, spec) in WORDS.items():
        seen = collections.Counter()
        counts = count(spec, data, quran, seen, APART.get(key, ()))
        if "--print" in sys.argv:
            print(f"{key:12s} {sum(counts.values()):4d} ayahs {len(counts):3d} surahs  words {sum(seen.values())}  {dict(seen.most_common(9))}")
        if not counts:
            print(f"{key}: nothing matched"); continue
        rows.append(f'        "{key}": .init(name: "{says}", arabic: "{arabic}", counts: [{", ".join(f"{s}: {n}" for s, n in sorted(counts.items()))}]),')
    if "--print" in sys.argv:
        return
    names = ", ".join('"' + s["nameTransliteration"].replace('"', "") + '"' for s in quran)
    OUT.write_text("// GENERATED by Scripts/build_quran_mentions.py from the word-by-word lemmas and roots of the Hafs text.\n"
                   "// Do not edit by hand: change the script and run it again.\n\n#if os(iOS)\n"
                   "/// How many ayahs of each surah name a thing. A prophet's are in `ProphetFacts`.\nenum QuranMentions {\n"
                   "    struct Word { let name: String; let arabic: String; let counts: [Int: Int] }\n\n"
                   f"    static let surahNames = [{names}]\n\n    static let words: [String: Word] = [\n" + "\n".join(rows) + "\n    ]\n}\n#endif\n", encoding="utf-8")
    print(f"{OUT.relative_to(ROOT)}: {len(rows)} words")


if __name__ == "__main__":
    main()
