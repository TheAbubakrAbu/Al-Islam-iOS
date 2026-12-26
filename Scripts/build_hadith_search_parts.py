#!/usr/bin/env python3
"""Where each hadith's chain of narrators ends inside its search text, so the search can look in the
chain alone or in the hadith's own words alone: Resources/Data/Hadith/HadithSearchParts.bin.

Abu, 2026-12-14: "allow me to search by just chain or by text like if I search عزير maybe I just wanna
see the chain and maybe I just wanna see the matn but by default show both". The search reads each
hadith's prebuilt fold (HadithPack.swift: one Arabic and one English fold per row, matched byte by
byte), so a part of the hadith is a byte range of that fold. This file holds, per row:

  Arabic  the chain's end as a BYTE offset into the row's Arabic fold, and as the index of the
          display text's first word after the chain (the reader's words, split on whitespace as
          `HadithChainDecoder.tokens` splits them), which is where a result's highlight and excerpt
          are kept to their part. 0 and 0: no chain read, and the whole text is the hadith's words.
  English the number of words of an opening chain at the start of the English text ("Yahya related
          to me from Malik from Nafi", "Abu Hurayra reported", "it was narrated from Ali"), for a row
          with no narrator line of its own. A row WITH one needs nothing here: its fold is the text,
          a line break, then the narrator line, so the chain is what follows the last line break.
          0xFFFF: the whole English speaks of chains ("This hadith has been transmitted on the
          authority of ... through another chain"), Muslim's way of listing more roads.

How the Arabic end is found. The books that carry chains are read with build_hadith_chains.py's own
`parse`, the reading the chain diagrams are drawn from, but none of its refusals apply: a chain it
would not DRAW (a rare name, two roads that do not meet) still ends where it ends. Where the reading
took a piece of the report for a narrator (a stop word inside the "name"), the chain ends before that
piece. A chain that refers back ("بهذا الإسناد", "مثله") ends at that word. Rows in the compilations
open with their Companion ("وعن أبي هريرة رضي الله عنه قال"), and the chain is him and his honorific.
The Companion and his honorific are the chain's, never the text's: a search of the chain alone for
"أبي هريرة" is a search for what he narrated.

Every Arabic cut is checked against the real fold: the fold is rebuilt word by word with the app's own
rules (`HadithFold.arabic`, ported below) and must come out byte for byte as stored, or the row gets no
cut. The app checks again that a cut lands on a word edge.

    python3 Scripts/build_hadith_search_parts.py           # writes the file, prints coverage
    python3 Scripts/build_hadith_search_parts.py --stats   # coverage only
    python3 Scripts/build_hadith_search_parts.py --show bukhari 4580   # one row's two parts

Layout (little-endian): "HSPT", u16 version 1, u16 book count; per book: u8 slug length, the slug,
u32 rows, u32 offset, u32 compressed length, u32 raw length; then per book one LZFSE block holding
three columns of u16, rows long each: Arabic byte cut, Arabic word cut, English opening words.
"""
import struct
import sys
import unicodedata
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "Scripts"))
import reblock_packs as packs  # noqa: E402
import build_hadith_chains as chains  # noqa: E402
from dotless_yaa import dotting  # noqa: E402

HADITH = ROOT / "Resources/Data/Hadith"
OUT = HADITH / "HadithSearchParts.bin"
MAGIC = b"HSPT"
VERSION = 1
WHOLE = 0xFFFF

# MARK: - The Arabic fold, as HadithFold.arabic builds it

CANON = {0x0670: 0x0627, 0x0671: 0x0627, 0x0623: 0x0627, 0x0625: 0x0627, 0x0622: 0x0627, 0x0672: 0x0627,
         0x0673: 0x0627, 0x0675: 0x0627, 0x0624: 0x0648, 0x0626: 0x064A, 0x0621: None, 0x0674: None,
         0x0676: 0x0648, 0x0677: 0x0648, 0x0678: 0x064A, 0x06E5: 0x0648, 0x06E6: 0x064A, 0x0649: 0x0627,
         0x0629: 0x0647}
STRIP = set(range(0x064B, 0x0660)) | set(range(0x06D6, 0x06EE)) | {0x0670, 0x0657, 0x0674, 0x0656}


def unwanted(ch):
    if ch in "&|!#":
        return False
    cat = unicodedata.category(ch)
    return cat[0] in "PS" or cat in ("Mn", "Mc", "Me")


def first_pass(token):
    """The letter folds and the strip of punctuation, symbols and marks: what decides whether a word
    keeps a place in the fold (whitespace is collapsed after this pass)."""
    out = []
    for ch in dotting(token):
        mapped = CANON.get(ord(ch), ch) if ord(ch) in CANON else ch
        if mapped is None:
            continue
        if isinstance(mapped, int):
            mapped = chr(mapped)
        if unwanted(mapped):
            continue
        out.append(mapped)
    return "".join(out).lower()


def second_pass(text):
    return "".join("ا" if ord(c) == 0x0671 else c for c in text if ord(c) not in STRIP)


def fold_slots(raw_tokens):
    """(the fold rebuilt from the words, for each word its slot in the fold or None when it has none)."""
    slots, kept = [], []
    for token in raw_tokens:
        first = first_pass(token)
        if first:
            slots.append(len(kept))
            kept.append(second_pass(first))
        else:
            slots.append(None)
    return " ".join(kept), slots, kept


# MARK: - Where the chain ends

PRONOUN_OPENINGS = {"عنه", "وعنه", "عنها", "وعنها", "عنهما", "وعنهما", "عنهم", "وعنهم"}
REFER_WORDS = {"بهذا", "باسناده", "باسناد", "الاسناد"} | chains.REFERS


def not_a_name(k):
    return k in chains.NOT_NAME or (k in chains.STOP and k not in chains.STOP_ALLOW_IN_NAME)


def first_bad(chain, keys):
    """Where the chain ends when the reading took a piece of the report for a narrator: at the first
    word of that piece no name holds ("بهذا" in "عن حاتم بن أبي صغيرة بهذا الإسناد", which keeps
    Hatim), or before the piece's word of transmission when it opens with one ("أن هذه الآية"). None
    when every piece can be a name. A long lineage is a name ("عبد الرحمن بن عبد الله بن عبد الرحمن
    بن أبي صعصعة"): the diagrams' eight-word limit is about drawing, not about where a chain ends."""
    worst = None
    for road in chain["roads"]:
        for layer in road:
            for node in layer:
                span = [j for j in range(node.first, node.last + 1) if keys[j]]
                ks = [keys[j] for j in span]
                before = node.verb if node.verb is not None else node.first
                if not ks or ks == ["و"] or ks == ["او"]:
                    at = before
                else:
                    # The word after "عبد" is the name's own ("عبد النبي"), whatever it is.
                    checked = span[2:] if ks[0] == "عبد" and len(span) > 1 else span
                    inside = next((j for j in checked if not_a_name(keys[j]) or keys[j] in REFER_WORDS), None)
                    if inside is None:
                        if len(ks) <= 16:
                            continue
                        at = before
                    else:
                        at = inside if inside > span[0] else before
                worst = at if worst is None else min(worst, at)
    return worst


def companion_opening(raw, keys):
    """"وعن أبي هريرة رضي الله عنه قال": the compilations' opening, the Companion and his honorific."""
    n = len(keys)
    i = 0
    while i < n and (not keys[i] or all(unicodedata.category(c)[0] == "N" for c in keys[i])):
        i += 1
    # A label before the Companion: Riyad as-Salihin's "الخامس: عن أبي أمامة".
    if i + 1 < n and keys[i] not in ("عن", "وعن") and raw[i].strip("‏‎").endswith(":"):
        i += 1
    if i >= n:
        return 0
    if keys[i] in PRONOUN_OPENINGS:
        j = i + 1
        while j < n and not keys[j]:
            j += 1
        return j + chains.honorific(keys, j)
    if keys[i] not in ("عن", "وعن"):
        return 0
    j, named = i + 1, 0
    while j < n and j < i + 14:
        k = keys[j]
        if not k:
            j += 1
            continue
        h = chains.honorific(keys, j)
        if h:
            return j + h if named else 0
        if k in chains.SAY or k in chains.ANN or k in chains.THAT or k in chains.STRONG or chains.is_prophet(keys, j):
            break
        named += 1
        j += 1
        if raw[j - 1].endswith((":", "،", ",")):
            break
    return j if named and j < n else 0


def repaired(raw):
    """The words with a stray dash read as a comma. The reading passes over an aside between two
    dashes, and gives a row up when a dash has no partner ("عن أبي سعيد رضى الله عنه ـ عن النبي ﷺ",
    160 rows of al-Bukhari alone). The words keep their places."""
    out, i = list(raw), 0
    bare = [t.strip("‏‎") in chains.DELIMS for t in raw]
    while i < len(out):
        if bare[i]:
            partner = next((j for j in range(i + 1, min(i + 12, len(out))) if bare[j]), None)
            if partner is None:
                out[i] = "،"
            else:
                i = partner
        i += 1
    return out


def read_chain(raw, keys):
    """The index of the first word after the chain `raw` opens with (0: none read)."""
    chain, why = chains.parse(" ".join(raw), max_scan=400)
    if why == "dash":
        raw = repaired(raw)
        chain, why = chains.parse(" ".join(raw), max_scan=400)
    if why == "empty":
        # A link names no one ("عن خادم النبي ﷺ", "أن ابنة للنبي ﷺ أرسلت"): the chain ends before it.
        # The cut is the furthest word of transmission the reading reaches without that link.
        links = [j for j in range(1, min(len(raw), 400)) if keys[j] in chains.STRONG or keys[j] in chains.ANN]
        for j in reversed(links):
            chain, why = chains.parse(" ".join(raw[:j]), max_scan=400)
            if chain:
                break
    if chain:
        cut, bad = chain["end_at"], first_bad(chain, keys)
        return cut if bad is None else min(cut, bad)
    if why == "refers":
        return next((j for j, k in enumerate(keys[:400]) if k in REFER_WORDS), 0)
    return 0


# The words that may stand between two pieces of one chain beside the narrators' own names: who said
# what ("وقال الآخران"), how it was taken ("قراءة عليه وأنا أسمع", "وسمعته أنا من"), a narrator left
# unnamed ("عن رجل من أهل الكوفة"), and a reference back ("نحوه").
BETWEEN = {"قال", "وقال", "فقال", "قالت", "وقالت", "قالا", "قالوا", "يقول", "لي", "لنا", "انا", "وانا", "اسمع", "عليه", "قراه",
           "قراءه", "وسمعته", "سمعته", "سمعه", "من", "عن", "وعن", "في", "حديثه", "ح", "هو", "وهو", "يعني", "ان", "انه",
           "انها", "رجل", "رجلا", "اهل", "بني", "ال", "كان", "الاخر", "الاخران", "الاخرون", "الاخرين", "ابي", "كتابه",
           "كتابي", "كتاب", "الحديث", "حديثا", "حديث", "فذكر", "وذكر", "ذكر", "بهذا", "هذا", "الاسناد", "باسناده", "باسناد",
           "نحوه", "مثله", "بمثله", "بنحوه", "بمعناه", "نحو", "مثل", "واللفظ", "اللفظ", "لفظ", "له", "وحده", "ايضا", "ثم", "ابو",
           "روي", "وروي", "ورواه", "رواه", "ويذكر", "يذكر", "وذكره", "وزاد", "زاد", "وزادني", "وقد", "قد", "مره", "اخري", "عبد",
           "الرحمن", "الله", "او", "و"}
# "He told me", "she told us": the next link of a chain, never "tell them".
TOLD = {f"{p}{w}" for p in ("", "و", "ف") for w in (
    "حدثنا", "حدثني", "حدثتنا", "حدثتني", "اخبرنا", "اخبرني", "اخبرتنا", "اخبرتني", "انبانا", "انباني", "نبانا", "ثنا",
    "حدثناه", "حدثنيه", "اخبرناه", "اخبرنيه", "سمعت", "قرات")}
NAMES = set()


def learn_names(texts):
    """The words narrators are named with: those in the first two generations of every chain read, three
    times at least. Nothing of a report stands there, so a verb or a noun of one is not among them."""
    counts = {}
    for arabic in texts:
        chain, _ = chains.parse(arabic, max_scan=400)
        if not chain:
            continue
        keys = [chains.key(t) for t in arabic.split()]
        for road in chain["roads"]:
            for layer in road[:2]:
                for node in layer:
                    ks = [k for k in keys[node.first:node.last + 1] if k]
                    if len(ks) <= 8 and not any(not_a_name(k) for k in ks):
                        for k in ks:
                            counts[k] = counts.get(k, 0) + 1
    NAMES.update(k for k, n in counts.items() if n >= 3)


def named(k):
    return k in NAMES or (k[:1] == "و" and k[1:] in NAMES)


def next_link(keys, cut):
    """Where the chain goes on after `cut`: a word of transmission with nothing but names and the words
    of BETWEEN before it ("نحوه قال أخبرني", "قال ابن شهاب وأخبرني", "وسمعته أنا من فلان حدثنا"). None
    when the words before it are the report's. "عن" counts only after a "said" and a name ("وقال الليث
    عن يونس"), for a report is full of its own ("نهى عن")."""
    seen, j, people = 0, cut, 0
    opened = None
    while j < len(keys) and seen < 14:
        k = keys[j]
        if not k:
            j += 1
            continue
        if chains.is_prophet(keys, j):
            return None
        h = chains.honorific(keys, j)
        if h:
            j += h
            continue
        if k in TOLD and not (seen == 0 and k in ("سمعت", "قرات")):
            return j
        if k in ("عن", "وعن") and people and opened in SAID_IT:
            return j
        if opened is None:
            opened = k
        if k not in BETWEEN:
            if not named(k) or not_a_name(k):
                return None
            people += 1
        seen += 1
        j += 1
    return None


SAID_IT = {"قال", "وقال", "روي", "وروي", "ورواه", "رواه", "ويذكر", "يذكر", "وذكره", "وذكر", "وقد", "وزاد"}


def arabic_cut(arabic):
    """The index of the first word after the chain (0: none read)."""
    raw = arabic.split()
    if not raw:
        return 0
    keys = [chains.key(t) for t in raw]
    cut = read_chain(raw, keys)
    if not cut:
        cut = companion_opening(raw, keys)
    # The reading stops where a chain is interrupted, and so before most of one: go on from there.
    for _ in range(8):
        link = next_link(keys, cut)
        if link is None:
            break
        more = read_chain(raw[link:], keys[link:]) or companion_opening(raw[link:], keys[link:])
        if not more:
            break
        cut = link + more
    return max(0, min(cut, len(raw)))


# MARK: - The English opening chain

SPEECH = {"reported", "said", "narrated", "related", "transmitted", "told", "says", "heard", "informed",
          "stated", "reports", "narrates", "relates", "saying", "asked"}
PRONOUNS = {"he", "she", "they", "i", "we", "and", "the", "a", "in", "when", "if", "on", "there"}


def english_opening(fold):
    """Words of the chain an English text opens with, for a row with no narrator line."""
    words = fold.split("\n")[0].split(" ")
    n = len(words)
    if n == 0 or not words[0]:
        return 0
    head = " ".join(words[:6])
    if head.startswith(("this hadith has been", "this tradition has been", "a hadith like this has been")):
        return WHOLE
    if head.startswith("it was narrated"):
        k = 3
        if k < n and words[k] == "from":
            k += 1
            while k < min(n, 40) and words[k] not in ("that", "said", "who", "saying"):
                k += 1
            return k if 4 < k < n else 0
        if k < n and words[k] == "that":
            k += 1
            while k < min(n, 40) and words[k] not in SPEECH:
                k += 1
            return k if 4 < k < n else 0
        return 0
    if words[0] in PRONOUNS:
        return 0
    k = 0
    while k < min(n, 12) and words[k] not in SPEECH:
        k += 1
    if not 0 < k < min(n, 12):
        return 0
    relayed = {"related", "narrated", "transmitted"}
    if words[k] in relayed and k + 1 < n and words[k + 1] in ("to", "from"):
        # "yahya related to me from malik from nafi that ...", "ismail narrated to us from sulayman
        # from anas reported ...": the road of names, up to its "that" or its last narrator's word
        j = k + 1
        while j < min(n, 40) and words[j] != "that" and words[j] not in (SPEECH - relayed):
            j += 1
        return j if j < n else 0
    return k


# MARK: - Build

def build_book(path):
    pack = packs.Hpk(path.read_bytes())
    texts, folds = pack.text_rows(), pack.search_rows()
    arabic_bytes, arabic_words, english_words = [], [], []
    stats = {"rows": len(texts), "chain": 0, "unaligned": 0, "english_line": 0, "english_opening": 0}
    for row in range(len(texts)):
        arabic = texts[row][0].decode()
        narrator = texts[row][1].decode()
        fold = folds[row][0]
        rebuilt, slots, kept = fold_slots(arabic.split())
        cut_word = arabic_cut(arabic)
        cut_byte = 0
        if cut_word and rebuilt.encode() != fold:
            stats["unaligned"] += 1
            cut_word = 0
        elif cut_word:
            slot = next((s for s in slots[cut_word:] if s is not None), len(kept))
            if slot == 0:
                cut_word = 0
            elif slot >= len(kept):
                cut_byte = len(fold)
            else:
                cut_byte = len(" ".join(kept[:slot]).encode()) + 1
            if cut_byte > 0xFFF0:
                cut_word, cut_byte = 0, 0
        if cut_word:
            stats["chain"] += 1
        arabic_bytes.append(cut_byte)
        arabic_words.append(cut_word if cut_byte else 0)
        opening = 0
        if narrator.strip():
            stats["english_line"] += 1
        else:
            opening = english_opening(folds[row][1].decode())
            if opening:
                stats["english_opening"] += 1
        english_words.append(opening)
    raw = b"".join(struct.pack(f"<{len(col)}H", *col) for col in (arabic_bytes, arabic_words, english_words))
    return raw, stats, (texts, folds, arabic_bytes, arabic_words, english_words)


def write(books):
    header = bytearray(MAGIC + struct.pack("<HH", VERSION, len(books)))
    entries_size = sum(1 + len(slug.encode()) + 16 for slug, _ in books)
    cursor = len(header) + entries_size
    entries, payloads = bytearray(), bytearray()
    for slug, raw in books:
        blob = packs.encode(packs.CODEC_LZFSE, raw)
        name = slug.encode()
        rows = len(raw) // 6
        entries += struct.pack("<B", len(name)) + name + struct.pack("<IIII", rows, cursor, len(blob), len(raw))
        payloads += blob
        cursor += len(blob)
    data = bytes(header + entries + payloads)
    OUT.write_bytes(data)
    return data


def read_back(data):
    assert data[:4] == MAGIC
    version, count = struct.unpack_from("<HH", data, 4)
    p = 8
    out = {}
    for _ in range(count):
        size = data[p]
        slug = data[p + 1:p + 1 + size].decode()
        p += 1 + size
        rows, offset, length, raw_length = struct.unpack_from("<IIII", data, p)
        p += 16
        out[slug] = packs.decode(packs.CODEC_LZFSE, data[offset:offset + length], raw_length)
    return out


def learn():
    learn_names(row[0].decode() for path in sorted(HADITH.glob("*.hpk"))
                for row in packs.Hpk(path.read_bytes()).text_rows())


def show(slug, row):
    learn()
    raw, _, (texts, folds, ab, aw, ew) = build_book(HADITH / f"{slug}.hpk")
    fold = folds[row][0].decode() if isinstance(folds[row][0], bytes) else folds[row][0]
    fold_bytes = folds[row][0]
    print("ARABIC CHAIN:", fold_bytes[:ab[row]].decode())
    print("ARABIC TEXT :", fold_bytes[ab[row]:].decode()[:300])
    print("DISPLAY CHAIN WORDS:", " ".join(texts[row][0].decode().split()[:aw[row]]))
    english = folds[row][1].decode()
    if texts[row][1].decode().strip():
        cut = english.rfind("\n")
        print("ENGLISH CHAIN (line):", english[cut + 1:])
        print("ENGLISH TEXT:", english[:cut][:200])
    else:
        n = ew[row]
        words = english.split(" ")
        print("ENGLISH CHAIN (opening):", "WHOLE" if n == WHOLE else " ".join(words[:n]))
        print("ENGLISH TEXT:", "" if n == WHOLE else " ".join(words[n:])[:200])


def main():
    if "--show" in sys.argv:
        at = sys.argv.index("--show")
        show(sys.argv[at + 1], int(sys.argv[at + 2]))
        return
    learn()
    books = []
    totals = {"rows": 0, "chain": 0, "english_line": 0, "english_opening": 0}
    for path in sorted(HADITH.glob("*.hpk")):
        raw, stats, _ = build_book(path)
        books.append((path.stem, raw))
        for key in totals:
            totals[key] += stats[key]
        n = stats["rows"]
        print(f"{path.stem:22} {n:6} rows  Arabic chain {stats['chain'] / n:6.1%}  (fold mismatch {stats['unaligned']:4})  "
              f"English line {stats['english_line']:6}  opening {stats['english_opening']:5}")
    n = totals["rows"]
    print(f"{'all':22} {n:6} rows  Arabic chain {totals['chain'] / n:6.1%}  English line {totals['english_line']}  "
          f"opening {totals['english_opening']}")
    if "--stats" in sys.argv:
        return
    data = write(books)
    back = read_back(data)
    for slug, raw in books:
        assert back[slug] == raw, slug
    print(f"{OUT.relative_to(ROOT)}: {len(data)} bytes, read back and verified")


if __name__ == "__main__":
    main()
