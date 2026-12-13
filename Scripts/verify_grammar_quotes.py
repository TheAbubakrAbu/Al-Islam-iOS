#!/usr/bin/env python3
"""Check (and with --fix, repair) the Arabic on the Arabic Grammar pages.

    python3 Scripts/verify_grammar_quotes.py iPhone/Islam/Arabic/Grammar*.swift [--fix]

1. Every `arabic: "...", reference: "S:A"` pair (a course example or check quoting the Quran) must be the
   Hafs text of that ayah in Quran-Tajweed-Engine/sources/Quran.json, byte for byte: whole words, in
   order, the waqf signs left out. The editing tools write Arabic in Unicode's canonical (NFC) order,
   a vowel BEFORE its shaddah and ا + ٓ composed into آ, while the source stores shaddah first and
   ا + ٓ apart; --fix rewrites a quote that matches once both sides are NFC with the source's own bytes.
2. A quote followed by `parts: [ ... ]` (a course example, before the next `.quran(`/`.made(`) must be
   rebuilt by its `.job("...")`/`.plain("...")`/`.focus("...")` strings in order, with only spaces left over (both sides
   NFC). --fix rewrites each part to the source's bytes: the shortest slice of the fixed quote, after
   any spaces, whose NFC is the part's.
3. Elsewhere in the files, vowel-before-shaddah and a precomposed آ are counted as a note only: the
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
NEXT_EXAMPLE = re.compile(r'\.(?:quran|made)\(')
PARTS = re.compile(r'parts:\s*\[')
PART = re.compile(r'\.(?:job|plain|focus)\(\s*"((?:[^"\\]|\\.)*)"')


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
    part_sets = 0
    for path in args:
        original = open(path, encoding='utf-8').read()
        text = original

        def repair(match):
            """The match's text with its quote fixed, and the quote as it now reads (or None)."""
            nonlocal problems, quotes
            quotes += 1
            raw, surah, ayah = match.group(1), int(match.group(2)), int(match.group(3))
            phrase = unswift(raw)
            source = quran.get((surah, ayah))
            if source is None:
                print(f'{path}: {surah}:{ayah} is not an ayah')
                problems += 1
                return match.group(0), phrase
            if phrase in source:
                return match.group(0), phrase
            exact = source_bytes(phrase, source)
            if exact and fix:
                return match.group(0).replace(raw, exact, 1), exact
            problems += 1
            if exact:
                print(f'{path}: {surah}:{ayah} mark order differs (run with --fix): {phrase}')
            else:
                print(f'{path}: {surah}:{ayah} NOT IN THE AYAH: {phrase}\n    ayah: {source}')
            return match.group(0), phrase

        def parts_span(start):
            """The (open, close) of the `parts: [ ... ]` belonging to the quote that ends at `start`."""
            nxt = NEXT_EXAMPLE.search(text, start)
            end = nxt.start() if nxt else len(text)
            found = PARTS.search(text, start, end)
            if not found:
                return None
            depth, i, in_string = 1, found.end(), False
            while i < len(text) and depth:
                c = text[i]
                if in_string:
                    if c == '\\':
                        i += 1
                    elif c == '"':
                        in_string = False
                elif c == '"':
                    in_string = True
                elif c == '[':
                    depth += 1
                elif c == ']':
                    depth -= 1
                i += 1
            return found.end(), i - 1

        def repair_parts(span_text, quote, label):
            """The parts array's text, each part rewritten to the quote's bytes when --fix."""
            nonlocal problems, part_sets
            part_sets += 1
            parts = [unswift(m.group(1)) for m in PART.finditer(span_text)]
            nfc = lambda x: unicodedata.normalize('NFC', x)
            if nfc(''.join(parts).replace(' ', '')) != nfc(quote.replace(' ', '')):
                problems += 1
                print(f'{path}: {label} PARTS DO NOT REBUILD THE QUOTE: {" | ".join(parts)}\n    quote: {quote}')
                return span_text
            if not fix:
                return span_text
            pos, out, last_end = 0, [], 0
            for m in PART.finditer(span_text):
                part = unswift(m.group(1))
                while pos < len(quote) and quote[pos] == ' ':
                    pos += 1
                slice_ = None
                for end in range(pos + 1, len(quote) + 1):
                    if nfc(quote[pos:end]) == nfc(part):
                        slice_ = quote[pos:end]
                        break
                if slice_ is None:
                    problems += 1
                    print(f'{path}: {label} part not found in order: {part}')
                    return span_text
                pos += len(slice_)
                out.append(span_text[last_end:m.start(1)])
                out.append(m.group(1) if slice_ == part else slice_)
                last_end = m.end(1)
            out.append(span_text[last_end:])
            return ''.join(out)

        pieces, last = [], 0
        for match in PAIR.finditer(text):
            if match.start() < last:
                continue
            fixed, quote = repair(match)
            pieces.append(text[last:match.start()])
            pieces.append(fixed)
            last = match.end()
            span = parts_span(match.end())
            if span:
                open_, close = span
                pieces.append(text[last:open_])
                pieces.append(repair_parts(text[open_:close], quote, f'{match.group(2)}:{match.group(3)}'))
                last = close
        pieces.append(text[last:])
        text = ''.join(pieces)

        # The rest of the Arabic (teaching examples) is told, not failed: the older grammar pages mix
        # both orders, and either renders the same.
        order = len(VOWEL_THEN_SHADDA.findall(text))
        madda = text.count('\u0622')
        if order or madda:
            print(f'{path}: note: {order} vowel-before-shaddah, {madda} precomposed \u0622 outside the quotes')

        if fix and text != original:
            open(path, 'w', encoding='utf-8').write(text)
            print(f'{path}: rewritten')

    print(f'{quotes} Quran quotes checked, {part_sets} with parts, {problems} problem(s)')
    sys.exit(1 if problems else 0)


main()
