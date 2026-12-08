#!/usr/bin/env python3
"""Check (and with --fix, repair) the Arabic on the Arabic Grammar pages.

    python3 Scripts/verify_grammar_quotes.py iPhone/Islam/Arabic/Grammar*.swift [--fix]

1. Every `arabic: "...", reference: "S:A"` pair (a GrammarExampleRow quoting the Quran) must be the
   Hafs text of that ayah in Quran-Tajweed-Engine/sources/Quran.json, byte for byte: whole words, in
   order, the waqf signs left out. The editing tools write Arabic in Unicode's canonical (NFC) order,
   a vowel BEFORE its shaddah and ا + ٓ composed into آ, while the source stores shaddah first and
   ا + ٓ apart; --fix rewrites a quote that matches once both sides are NFC with the source's own bytes.
2. Elsewhere in the files, vowel-before-shaddah and a precomposed آ are counted as a note only: the
   older pages mix both orders, and both render the same.

Exits 1 when anything is still wrong.
"""
import json, os, re, sys, unicodedata

HERE = os.path.dirname(os.path.abspath(__file__))
QURAN = os.path.join(HERE, '..', '..', 'Quran-Tajweed-Engine', 'sources', 'Quran.json')

# Waqf signs and other marks the quotes leave out (not U+06DC, the small seen that is part of a word).
WAQF = re.compile('[\u06D6-\u06DB\u06DE\u06E9]')
VOWEL_THEN_SHADDA = re.compile('([\u064B-\u0650\u0652\u06E1])\u0651')
PAIR = re.compile(r'arabic:\s*"((?:[^"\\]|\\.)*)"\s*,\s*reference:\s*"(\d+):(\d+)"')


def unswift(s):
    return re.sub(r'\\u\{([0-9A-Fa-f]+)\}', lambda m: chr(int(m.group(1), 16)), s).replace('\\"', '"').replace('\\\\', '\\')


def load_quran():
    surahs = json.load(open(QURAN, encoding='utf-8'))
    text = {}
    for surah in surahs:
        for ayah in surah['ayahs']:
            plain = WAQF.sub('', ayah['textArabic'])
            text[(surah['id'], ayah['id'])] = re.sub(r'\s+', ' ', plain).strip()
    return text


def source_bytes(phrase, ayah):
    """The ayah's own words for `phrase`, when the two are the same words once NFC: else None."""
    words = ayah.split(' ')
    want = [unicodedata.normalize('NFC', w) for w in phrase.split(' ')]
    have = [unicodedata.normalize('NFC', w) for w in words]
    for start in range(len(words) - len(want) + 1):
        if have[start:start + len(want)] == want:
            return ' '.join(words[start:start + len(want)])
    return None


def main():
    args = [a for a in sys.argv[1:] if not a.startswith('--')]
    fix = '--fix' in sys.argv
    quran = load_quran()
    problems = 0
    quotes = 0
    for path in args:
        original = open(path, encoding='utf-8').read()
        text = original

        def repair(match):
            nonlocal problems, quotes
            quotes += 1
            raw, surah, ayah = match.group(1), int(match.group(2)), int(match.group(3))
            phrase = unswift(raw)
            source = quran.get((surah, ayah))
            if source is None:
                print(f'{path}: {surah}:{ayah} is not an ayah')
                problems += 1
                return match.group(0)
            if phrase in source:
                return match.group(0)
            exact = source_bytes(phrase, source)
            if exact and fix:
                return match.group(0).replace(raw, exact, 1)
            problems += 1
            if exact:
                print(f'{path}: {surah}:{ayah} mark order differs (run with --fix): {phrase}')
            else:
                print(f'{path}: {surah}:{ayah} NOT IN THE AYAH: {phrase}\n    ayah: {source}')
            return match.group(0)

        text = PAIR.sub(repair, text)

        # The rest of the Arabic (teaching examples) is told, not failed: the older grammar pages mix
        # both orders, and either renders the same.
        order = len(VOWEL_THEN_SHADDA.findall(text))
        madda = text.count('\u0622')
        if order or madda:
            print(f'{path}: note: {order} vowel-before-shaddah, {madda} precomposed \u0622 outside the quotes')

        if fix and text != original:
            open(path, 'w', encoding='utf-8').write(text)
            print(f'{path}: rewritten')

    print(f'{quotes} Quran quotes checked, {problems} problem(s)')
    sys.exit(1 if problems else 0)


main()
