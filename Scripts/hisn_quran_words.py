#!/usr/bin/env python3
"""Write the ayahs the Fortress of the Muslim quotes as the mushaf writes them.

Sixteen entries of Hisn al-Muslim are Quran, whole or in part: Ayat al-Kursi, the last two ayahs of
al-Baqarah, the three surahs of refuge, the end of Ali 'Imran, the dua of riding. The import spells them the
ordinary way (السَّمَوَاتِ, الَّذِينَ ءَامَنُواْ with a full sukoon and no signs), one of them loses a word
(hisn-76 has 112:4 without its و) and one a vowel (hisn-74, فَتَوَكّلْ). The app sets them in the mushaf's face,
beside the same ayahs in the reader, so they are written from the app's own Quran text
(Docs/Quran/Quran Spelling and Letter Colors.md, section 2).

`QURAN` below says which ayahs stand in which entry. Every quoted word is matched to the mushaf's by its
letters alone, in order, and the mushaf's word is put in its place. A passage that does not match, letter for
letter, stops the script: nothing is guessed. The import marks a passage in four ways, { }, (( )), ﴿ ﴾ and none;
all get the Quran's own brackets, ﴿ ﴾, and an ayah's number is written as the reader writes it (١٩٠, not {190}).

hisn_runs() (--runs) lists every run of words an entry shares with an ayah, which is how the table was made: read it
again after a new import.

What is NOT here: the words a hadith borrows from the Quran without quoting it (لا إله إلا أنت سبحانك,
له الملك وله الحمد, حسبي الله). They are the narration's, and are spelled as the narration is.

The spelling the import had is kept as `typed` on those entries, for the search only: a reader types الليل
and الكتاب, and the mushaf writes ٱلَّيۡل and ٱلۡكِتَٰب.

transliteration_marks.py --packs runs this on a fresh pack, once its Arabic is vowelled; an entry that has its
`typed` is done and is left alone.

Usage: python3 Scripts/hisn_quran_words.py [--check | --runs]
"""
import json, lzma, os, re, sys, unicodedata

HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PACK = os.path.join(HERE, "Resources", "Data", "Islam", "HisnDuas.json.xz")
QURAN_JSON = os.path.expanduser("~/Downloads/Islam/Quran-Tajweed-Engine/sources/Quran.json")

# entry: the passages it quotes, in the order they stand: (surah, first ayah, last ayah, words). `words` is None
# for whole ayahs, and how many words are quoted where the quote is a part of them.
BASMALA = (1, 1, 1, None)
REFUGE = [BASMALA, (112, 1, 4, None), BASMALA, (113, 1, 5, None), BASMALA, (114, 1, 6, None)]
QURAN = {
    "hisn-4": [(3, 190, 200, None)],
    "hisn-50": [(23, 14, 14, 4)],
    "hisn-70": REFUGE,
    "hisn-71": [(2, 255, 255, None)],
    "hisn-74": [(3, 159, 159, 8)],
    "hisn-75": [(2, 255, 255, None)],
    "hisn-76": REFUGE,
    "hisn-99": REFUGE,
    "hisn-100": [(2, 255, 255, None)],
    "hisn-101": [(2, 285, 286, None)],
    "hisn-110": [(32, 1, 2, 2), (67, 1, 1, 4)],
    "hisn-135": [(57, 3, 3, None)],
    "hisn-206": [(43, 13, 14, 13)],
    "hisn-207": [(43, 13, 14, 13)],
    "hisn-235": [(2, 201, 201, 11)],
    "hisn-236": [(2, 158, 158, 6)],
}
# Entries whose shown dua (`duaArabic`) leaves its passage out: the istikharah's ayah is the scholar's advice
# after the dua.
NOT_IN_DUA = {"hisn-74"}
# Words the import leaves out of an ayah: (entry, the words as it has them, as the ayah has them).
SLIPS = [("hisn-76", "وَلَمْ يُولَدْ * لَمْ يَكُن", "وَلَمْ يُولَدْ * وَلَمْ يَكُن")]

# Texts that are a passage and nothing else, with no brackets round it: the entry, or the dua taken out of it.
WITHOUT_BRACKETS = {"hisn-4", "hisn-135"}
ARABIC_DIGITS = str.maketrans("0123456789", "٠١٢٣٤٥٦٧٨٩")

PAUSES = "\u06D6\u06D7\u06D8\u06D9\u06DA\u06DB\u06DC"
WORD = re.compile(r"[\u0610-\u061A\u0621-\u065F\u0670-\u06D3\u06D5-\u06DC\u06DF-\u06ED]+")


def mushaf():
    out = {}
    for surah in json.load(open(QURAN_JSON, encoding="utf-8")):
        for ayah in surah["ayahs"]:
            out[surah["id"], ayah["id"]] = ayah["textArabic"].split()
    return out


def bare(word):
    """What two spellings of one word share: its letters without the alifs, the hamzas and their seats, and
    every mark. مَأۡوَىٰهُمۡ writes its alif as a yaa with the small alif over it, and ٱلَّيۡل has one lam."""
    word = re.sub("\u0649\u0670(?=[\u0621-\u064A])", "", word)
    return "".join("\u064A" if c == "\u0649" else c for c in word
                   if c not in "\u0621\u0622\u0623\u0624\u0625\u0626\u0627\u0671\u0640\u06E5\u06E6"
                   and not unicodedata.combining(c)).replace("\u0644\u0644", "\u0644")


def passage(text, words, start):
    """Where the first run of words in `text`, from `start` on, that reads as `words` or a part of them
    begins, and the pieces of the text it stands in: [(start, end, mushaf's word or words)]."""
    tokens = [(m.start(), m.end(), bare(m.group())) for m in WORD.finditer(text, start)]
    target = [bare(w) for w in words]
    best = None
    for t in range(len(tokens)):
        for w in range(len(target)):
            i, j, pieces = t, w, []
            while i < len(tokens) and j < len(target):
                if tokens[i][2] == target[j]:
                    pieces.append((tokens[i][0], tokens[i][1], words[j])); i += 1; j += 1
                elif i + 1 < len(tokens) and tokens[i][2] + tokens[i + 1][2] == target[j]:
                    # يَا أَيُّهَا is one word in the mushaf.
                    pieces.append((tokens[i][0], tokens[i + 1][1], words[j])); i += 2; j += 1
                else:
                    break
            if pieces and (best is None or len(pieces) > len(best[0])):
                best = (pieces, w, j)
        if best and best[2] == len(target) and best[1] == 0:
            break
    return best


def rewrite(entry_id, text, passages, quran):
    at, out = 0, text
    for surah, first, last, quoted in passages:
        words = [w for ayah in range(first, last + 1) for w in quran[surah, ayah]]
        found = passage(out, words, at)
        if not found or len(found[0]) != (quoted or len(words)):
            got = " ".join(p[2] for p in found[0]) if found else "nothing"
            sys.exit(f"{entry_id}: {surah}:{first}-{last} does not match; matched {got}")
        pieces, _, end = found
        if end < len(words):
            # The quote stops inside its ayah: a pause sign there tells the reader of words that do not follow.
            s, e, word = pieces[-1]
            pieces[-1] = (s, e, word.rstrip(PAUSES))
        shift = 0
        for at_piece, (s, e, word) in enumerate(pieces):
            if at_piece and "،" in out[pieces[at_piece - 1][1] + shift:s + shift]:
                # The mushaf has no commas.
                gap = slice(pieces[at_piece - 1][1] + shift, s + shift)
                kept = out[gap].replace("،", "")
                shift -= len(out[gap]) - len(kept)
                out = out[:gap.start] + kept + out[gap.stop:]
            out = out[:s + shift] + word + out[e + shift:]
            shift += len(word) - (e - s)
        at = pieces[-1][1] + shift
    return out


def punctuated(entry_id, text):
    """The passage's brackets, its ayah numbers and the stars between its ayahs, one way in every entry. A star stays
    on the line of the ayah it ends."""
    text = re.sub(r"\{(\d+)\}", lambda m: m.group(1).translate(ARABIC_DIGITS), text)
    text = re.sub(r"\{ *|\(\( *", "﴿", text)
    text = re.sub(r" *\}| *\)\)", "﴾", text)
    if entry_id in WITHOUT_BRACKETS and "﴿" not in text:
        text = "﴿" + text + "﴾"
    return re.sub(r"[ \u00A0]*\* *", "\u00A0* ", text)


def quote(entry, quran):
    """Spell the entry's ayahs as the mushaf does, in its whole Arabic and in the part a reader says."""
    for slip_id, wrong, right in SLIPS:
        if slip_id == entry["id"]:
            entry["arabic"] = entry["arabic"].replace(wrong, right)
    entry.setdefault("typed", entry["arabic"])
    for field in ("arabic", "duaArabic"):
        if entry.get(field) and not (field == "duaArabic" and entry["id"] in NOT_IN_DUA):
            entry[field] = punctuated(entry["id"], rewrite(entry["id"], entry[field], QURAN[entry["id"]], quran))


def hisn_runs(root, quran):
    """Every run of four words or more that an entry has in common with one ayah, outside the passages already done."""
    first = {}
    for ayah, words in quran.items():
        letters = [bare(w) for w in words]
        for i in range(len(letters) - 3):
            first.setdefault(tuple(letters[i:i + 4]), []).append((letters, ayah, i))
    for entry in root["entries"]:
        words = WORD.findall(re.sub("﴿[^﴾]*﴾", "", entry["arabic"]))
        letters, at = [bare(w) for w in words], 0
        while at < len(letters) - 3:
            best = (0, None)
            for ayah_letters, ayah, i in first.get(tuple(letters[at:at + 4]), []):
                n = 0
                while at + n < len(letters) and i + n < len(ayah_letters) and letters[at + n] == ayah_letters[i + n]:
                    n += 1
                best = max(best, (n, ayah), key=lambda run: run[0])
            if best[0]:
                print(entry["id"], "%d:%d" % best[1], " ".join(words[at:at + best[0]]))
            at += best[0] or 1


def main():
    check_only = "--check" in sys.argv
    root = json.loads(lzma.decompress(open(PACK, "rb").read()))
    quran = mushaf()
    if "--runs" in sys.argv:
        return hisn_runs(root, quran)
    by_id = {e["id"]: e for e in root["entries"]}
    changed = 0
    for entry_id in QURAN:
        before = dict(by_id[entry_id])
        quote(by_id[entry_id], quran)
        changed += by_id[entry_id] != before
    for entry in root["entries"]:
        if "typed" in entry and entry["id"] not in QURAN:
            sys.exit(f"{entry['id']} has a `typed` spelling and no passage here")
    print(f"{len(QURAN)} entries quote the Quran, {changed} rewritten")
    if check_only:
        sys.exit(1 if changed else 0)
    if changed:
        raw = json.dumps(root, ensure_ascii=False, separators=(",", ":")).encode("utf-8")
        with open(PACK, "wb") as f:
            f.write(lzma.compress(raw, preset=9))
        print(f"-> {PACK} ({os.path.getsize(PACK)} bytes)")


if __name__ == "__main__":
    main()
