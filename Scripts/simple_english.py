#!/usr/bin/env python3
"""Write the app's English without its transliteration marks: en-UM.lproj, beside en.lproj, in each target.

The reader turns the marks off in Settings > Tashkeel and Marks (Abu, 2026-12-24), and the app then opens in
"en-UM", a second English table (`AppLanguage.simpleEnglish`, Localization.swift, which says why that name:
App Store Connect refused two others). Nobody keeps that table: this phase
makes it from the marked one at every build, so a text that gets its marks today has its plain form in the
same build.

    python3 "${PROJECT_DIR}/Scripts/simple_english.py"      # the iPhone target's build phase
    python3 Scripts/simple_english.py --plain "Ṣaḥīḥ"       # what a text becomes

The Watch, Complication and Widget get theirs from trim_strings.py, which calls `write` once it has trimmed
their tables. The phase comes after Copy Bundle Resources and skips itself when nothing it reads has changed.

A key missing from a table shows the KEY, not the English value. So the table holds every text whose plain form
is not its key: the ones with an English value, and the keys that carry marks themselves and have none.

`plain` follows the rules of `LatinMarks` in Localization.swift, which also says why; LatinMarksTests compares
the two over the app's whole table, so change both.
"""
import glob
import hashlib
import json
import os
import plistlib
import re
import shutil
import sys
import zlib

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
sys.dont_write_bytecode = True

LPROJ = "en-UM.lproj"
RETIRED = ("en-simple.lproj", "en-GS.lproj")      # its names until 2026-12-30, still in a product built before (ITMS-90176)
TABLE = "Localizable.strings"
PLURALS = "Localizable.stringsdict"
DATA_PACK = "DataStrings.deflate"

MARKED = "āīūĀĪŪḥṣḍṭẓḤṢḌṬẒ"
LETTERS = {ord(m): p for m, p in zip(MARKED, "aiuAIUhsdtzHSDTZ")} | {ord("ʿ"): None, ord("ʾ"): None}
DOTTED = set("ḥṣḍṭẓḤṢḌṬẒ")
KEEP_DOTS = {k: v for k, v in LETTERS.items() if chr(k) not in DOTTED}
LETTER_NAMES = {"ḥāʾ", "ṣād", "ḍād", "ṭāʾ", "ẓāʾ", "ḥāʾs", "ṣāds", "ḍāds", "ṭāʾs", "ẓāʾs"}
SHARED_WITH_ENGLISH = {"as", "at", "an", "in", "is", "al", "ad", "said", "arab", "quran", "muhammad", "adam", "islam",
                       "allah", "sahih", "surah", "surahs"}
HAS_MARK = re.compile(f"[{MARKED}ʿʾ]")
WORD = re.compile("[A-Za-z\u00C0-\u024F\u02BE\u02BF\u0300-\u036F\u1E00-\u1EFF]+")
ARTICLE = re.compile(f"[ṣḍṭẓṢḌṬẒ]-{WORD.pattern[:-1]}{{3}}")
UNPUNCTUATED = re.compile(f"[0-9:. ]*[{WORD.pattern[1:-2]} -]+")   # "2. Dhālika l-kitābu lā rayba"


def plain(text):
    if not HAS_MARK.search(text):
        return text
    words = [m.group() for m in WORD.finditer(text)]
    # A line of Arabic in English letters (a dua), not a sentence with a few such words: more than a third of its
    # words are marked, so nothing in it is being told apart. An ayah's has no punctuation past its number either.
    long = [w for w in words if len(w) > 1]
    marked = sum(1 for w in long if HAS_MARK.search(w))
    is_line = len(long) > 3 and 3 * marked > len(long)
    is_ayah = is_line and bool(UNPUNCTUATED.fullmatch(text))
    # The surah's own name, and its first letter.
    names_surah = len(words) == 1 or is_ayah and 2 * marked >= len(long)
    first, clashes = {}, set()
    for word in words if not is_line else ():
        written = word.lower()
        bare = written.translate(LETTERS)
        if len(bare) < 2 or bare in SHARED_WITH_ENGLISH or written in LETTER_NAMES:
            continue
        if first.setdefault(bare, written) != written:
            clashes.add(bare)

    def shown(match):
        word = match.group()
        written = word.lower()
        if len(word) == 1:
            # The article as it is said is part of its word: "ṣ-ṣalāh". A letter of a root is not: "ḍ-r-b".
            return word.translate(LETTERS) if is_ayah or ARTICLE.match(text, match.start()) else word
        if written in LETTER_NAMES and not (written == "ṣād" and names_surah):
            return word.translate(KEEP_DOTS)
        return word if written.translate(LETTERS) in clashes else word.translate(LETTERS)

    return WORD.sub(shown, text)


def plain_tree(value):
    if isinstance(value, str):
        return plain(value)
    if isinstance(value, dict):
        return {k: plain_tree(v) for k, v in value.items()}
    return value


def load(path):
    try:
        with open(path, "rb") as f:
            return plistlib.load(f)
    except FileNotFoundError:
        return {}


def simple_table(english, keys):
    """{key: plain text} for every text whose plain form is not its key."""
    table = {k: plain(v) for k, v in english.items()}
    for key in keys:
        if key not in table:
            table[key] = plain(key)
    return {k: v for k, v in table.items() if v != k}


def write(product, keys, data_keys=()):
    """Make en-UM.lproj in `product` from its en.lproj. `keys` are the target's texts, `data_keys` those
    that ship in DataStrings.deflate. Returns (texts, bytes)."""
    source, target = os.path.join(product, "en.lproj"), os.path.join(product, LPROJ)
    os.makedirs(target, exist_ok=True)
    for name in RETIRED:
        shutil.rmtree(os.path.join(product, name), ignore_errors=True)
    table = simple_table(load(os.path.join(source, TABLE)), keys)
    files = {TABLE: plistlib.dumps(table, fmt=plistlib.FMT_BINARY)}
    plurals = load(os.path.join(source, PLURALS))
    if plurals:
        files[PLURALS] = plistlib.dumps(plain_tree(plurals), fmt=plistlib.FMT_BINARY)
    pack = os.path.join(source, DATA_PACK)
    if data_keys or os.path.exists(pack):
        english = {}
        if os.path.exists(pack):
            with open(pack, "rb") as f:
                english = json.loads(zlib.decompress(f.read(), -15))
        data = simple_table(english, data_keys)
        packer = zlib.compressobj(9, zlib.DEFLATED, -15)
        text = json.dumps(data, ensure_ascii=False, sort_keys=True, separators=(",", ":")).encode("utf-8")
        files[DATA_PACK] = packer.compress(text) + packer.flush()
    for name in (TABLE, PLURALS, DATA_PACK):
        path = os.path.join(target, name)
        if name in files:
            with open(path, "wb") as f:
                f.write(files[name])
        elif os.path.exists(path):
            os.remove(path)
    return len(table), sum(map(len, files.values()))


def main(argv):
    if argv[:1] == ["--plain"]:
        print("\n".join(plain(text) for text in argv[1:]))
        return
    import trim_strings as trim
    built, folder = os.environ.get("TARGET_BUILD_DIR", ""), os.environ.get("UNLOCALIZED_RESOURCES_FOLDER_PATH", "")
    objects, work = os.environ.get("OBJECT_FILE_DIR_normal", ""), os.environ.get("DERIVED_FILE_DIR", "")
    if not (built and folder and objects and work):
        trim.fail("simple_english.py is a Run Script phase: TARGET_BUILD_DIR, UNLOCALIZED_RESOURCES_FOLDER_PATH, "
                  "OBJECT_FILE_DIR_normal and DERIVED_FILE_DIR must be set")
    product = os.path.join(built, folder)
    english = os.path.join(product, "en.lproj", TABLE)
    if not os.path.exists(english):
        trim.fail(f"no {english}: this phase must come after Copy Bundle Resources")
    files = glob.glob(os.path.join(objects, "**", "*.stringsdata"), recursive=True)

    def signature():
        read = [trim.CATALOG, os.path.abspath(__file__), english,
                *(os.path.join(product, LPROJ, name) for name in (TABLE, PLURALS)), *files]
        return hashlib.sha1(json.dumps(trim.file_stats(read)).encode()).hexdigest()

    stamp = os.path.join(work, "SimpleEnglish.stamp")
    try:
        with open(stamp) as f:
            if f.read() == signature():
                print("simple_english: up to date")
                return
    except OSError:
        pass
    with open(trim.CATALOG, encoding="utf-8") as f:
        keys = set(json.load(f)["strings"])
    keys |= set(trim.stringsdata(objects)[1])
    texts, size = write(product, keys)
    print(f"simple_english: {texts:,} texts without their marks, {size / 1e6:.1f} MB")
    os.makedirs(work, exist_ok=True)
    with open(stamp, "w") as f:
        f.write(signature())


if __name__ == "__main__":
    main(sys.argv[1:])
