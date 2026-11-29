#!/usr/bin/env python3
"""Whose words every hadith on the shelf ends with: marfoo' (raised to the Prophet), mawqoof (stopped
at a Companion) or maqToo' (cut off at a Successor or someone later), the first division the books of
the science make (Ibn Hajar, Nukhbat al-Fikar). Writes Resources/Data/Hadith/HadithAttribution.bin and
UnitTests/HadithAttributionSamples.swift.

Abu, 2026-11-29: "Can we also divide Hadiths by the three? Marfu mawquf and then the third one and if
u touch it it explains what it means".

It names the speaker, never the strength, and it ERRS TOWARD SAYING NOTHING: a row is placed only when
the chain and the words agree, and every rule below that cannot decide leaves the row unplaced.

  marfoo'  the row's chain reaches the Prophet (the chains pack's own verdict, `prophet`), or its words
           name him: "rasool Allah", "an-nabi" with its prefixes, "nabiyyuna", the salawat, his kunya Abu
           al-Qasim, or in the English "the Prophet", "Allah's Messenger" and the rest (the translators
           write "(the Prophet)" where the Arabic says only "he"). A Companion telling what he said,
           did, approved, or what he looked like is marfoo' by the books' definition.
  mawqoof  the chain stops at a Companion, and the words name no Prophet.
  maqToo'  the chain stops at a Successor or someone later, and the words name neither the Prophet nor
           a Companion (a Successor asking Ibn Abbas is Ibn Abbas's word, not his).

  A Companion and a Successor are told apart by the chains themselves: in every raised chain the
  narrator at the top is the first generation. A narrator who stands there in at least 60% of his
  raised chains (and three of them) is a Companion; one who stands there in no more than 5% (and five
  of them) is a Successor or later; anyone between, or seen too seldom, is unknown, and so is his row.

  Left unplaced on purpose:
  - a row that only points at another ("فذكر الحديث", "مثله", "نحوه", "بهذا الإسناد"; "a similar
    report"): its words are elsewhere.
  - a Companion telling the Sunnah, an order or a ban, or what was done in the Prophet's time ("من
    السنة", "أمرنا", "نهينا", "كنا نفعل", "على عهد"): most scholars rule these marfoo' though they name
    no one, and the app does not rule.
  - an unraised row of the Musnad (Ahmad arranged it by Companion, of raised narrations): such a row
    is a pointer or a story of the Prophet told with "he" alone, which no rule here can read.
  - a row with no chain the app can read and no word of the Prophet.

Rows are numbered as the shelf's packs (`islam_packs.Hadith`, the app's `HadithBookData.Hadith.row`).
Rerun after any .hpk rebuild or chains rebuild (HadithAttributionTests holds the file to the samples).

    python3 Scripts/build_hadith_attribution.py [--audit KIND N]

Layout (little endian): "HAT1", u8 books; per book u8 slug length, the slug, u32 rows, u32 where its
bits start; then each book's bits, row r at byte r / 4, bits (r % 4) * 2: 0 unplaced, 1 marfoo',
2 mawqoof, 3 maqToo'.
"""
import random
import re
import struct
import sys
from collections import Counter, defaultdict
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "Scripts"))
from islam_packs import Hadith  # noqa: E402
import build_isnad_trees as trees  # noqa: E402

chains = trees.chains
OUT = ROOT / "Resources/Data/Hadith/HadithAttribution.bin"
SAMPLES = ROOT / "UnitTests/HadithAttributionSamples.swift"
NONE, MARFOO, MAWQOOF, MAQTOO = 0, 1, 2, 3
NAMES = {MARFOO: 'marfoo', MAWQOOF: 'mawqoof', MAQTOO: 'maqtoo'}

COMPANION_SHARE, COMPANION_SEEN = 0.6, 3
SUCCESSOR_SHARE, SUCCESSOR_SEEN = 0.05, 5
# The Musnad: raised narrations by design (see the header).
NO_ATHAR = {'ahmed'}
# Rows checked by hand (the header's examples), written into the samples and asserted here.
CHECKED = {('bukhari', 1): MARFOO, ('malik', 19): MAWQOOF, ('malik', 1534): MAWQOOF,
           ('aladab_almufrad', 580): MAWQOOF, ('abudawud', 1561): MAQTOO, ('darimi', 256): MAQTOO,
           ('malik', 1470): MAQTOO, ('ahmed', 11749): NONE, ('bukhari', 4557): NONE}

TASHKEEL = re.compile('[ؐ-ًؚ-ٰٟۖ-ۭـ]')
PROPHET_AR = re.compile(r'رسول الله|رسول اللّه|نبي الله|(?<!\w)(?:نبيه|نبينا|نبيكم)(?!\w)|صلى الله عليه وسلم|ﷺ'
                        r'|(?<!\w)[وف]?(?:[بك]?ال|لل)(?:نبي|رسول)(?!\w)|(?<!\w)اب[ويا] القاسم(?!\w)')
PROPHET_EN = re.compile(r"the Prophet|Allah's Messenger|Messenger of Allah|Apostle of Allah|Allah's Apostle|"
                        r"Prophet of Allah|\(ﷺ\)|ﷺ|\(SAW\)|\[SAW\]|p\.b\.u\.h|peace be upon him|"
                        r"may Allah bless him and grant him peace", re.I)
RULING_AR = re.compile(r'(?<!\w)(?:من )?(?:ال)?سنة|(?<!\w)[وف]?(?:امرنا|نهينا|امر الناس|نهي الناس)(?!\w)'
                       r'|كنا (?:لا |ما )?(?:نؤمر|نومر|ننهي|ننهى|نفعل|نقول|نعد|نصلي|نخرج|نرى|نري)|على عهد|علي عهد')
RULING_EN = re.compile(r"\bsunnah\b|\bwe were (?:ordered|commanded|forbidden|told)\b|\bwe used to\b|"
                       r"\blifetime of\b|\bin the time of\b|\bduring the time of\b", re.I)
POINTER_AR = re.compile(r'(?<!\w)(?:فذكر|فذكره|وذكر|بمثله|مثله|بنحوه|نحوه|بمعناه|معناه|باسناده)(?!\w)|بهذا الاسناد|(?<!\w)و?زاد فيه')
POINTER_EN = re.compile(r"similar (?:report|hadith|narration)|a similar|with (?:a slight variation|the same chain)|the rest of the (?:hadith|narration)|"
                        r"has been narrated (?:on the authority|through)|this hadith has been (?:narrated|reported|transmitted)", re.I)
HONORIFIC = re.compile(r'رضي الله عن')
HONORIFIC_EN = re.compile(r"\(ra\)|\(r\.a\.?\)|may Allah be pleased with (?:him|her|them)", re.I)
# "عبد الله" alone, the Kufans' name for Ibn Mas'ud: a Successor's row that names him is not his own word.
BARE_ABDULLAH = re.compile(r'(?<!\w)[وف]?عبد الله(?! بن)(?!\w)')


def fold(text):
    return TASHKEEL.sub('', text or '').replace('أ', 'ا').replace('إ', 'ا').replace('آ', 'ا')


def generations(chain_rows):
    """{narrator id: 1 (a Companion), 2 (a Successor or later) or None} and the Companions' names."""
    seen = defaultdict(Counter)
    names = {}
    for (parsed, raw, keys) in chain_rows.values():
        for path in trees.paths(parsed):
            for depth, node in enumerate(path, start=1):
                if not node.narrator:
                    continue
                if node.narrator not in names:
                    names[node.narrator] = tuple((chains.narrator_key(chains.node_key(node, keys)) or '').split())
                if parsed['prophet']:
                    seen[node.narrator][min(depth, 2)] += 1
    out = {}
    for narrator, counts in seen.items():
        total = sum(counts.values())
        share = counts[1] / total
        if total >= COMPANION_SEEN and share >= COMPANION_SHARE:
            out[narrator] = 1
        elif total >= SUCCESSOR_SEEN and share <= SUCCESSOR_SHARE:
            out[narrator] = 2
    companions = {names[n] for n, g in out.items() if g == 1 and names.get(n)}
    return out, companions


def names_a_companion(keys, companions):
    """Whether the words name a Companion, folded as the chains file a name (`norm_name`: no leading
    article but in "الله"; `narrator_key`: "أبي"/"أبا" read as "أبو"), so "عمر بن الخطاب" and "أبا
    سعيد الخدري" in a sentence meet the names their chains carry."""
    tokens = [chains.norm_name(k) for k in keys if k]
    tokens = ['ابو' if k in ('ابي', 'ابا') else k for k in tokens]
    return any(tuple(tokens[i:i + n]) in companions for i in range(len(tokens)) for n in (4, 3, 2, 1))


def classify(slug, item, chain, generation, companions, why):
    arabic, english = fold(item.arabic), (item.narrator or '') + ' ' + (item.text or '')
    if chain is None:
        if PROPHET_AR.search(arabic) or PROPHET_EN.search(english):
            why['marfoo: its words name the Prophet (no chain read)'] += 1
            return MARFOO
        why['none: no chain, no word of the Prophet'] += 1
        return NONE
    parsed, raw, keys = chain
    if parsed['prophet']:
        why['marfoo: the chain reaches the Prophet'] += 1
        return MARFOO
    if PROPHET_AR.search(arabic) or PROPHET_EN.search(english):
        why['marfoo: its words name the Prophet'] += 1
        return MARFOO
    last = max(node.last for layers in [parsed['shared']] + parsed['branches'] for layer in layers for node in layer)
    matn = fold(' '.join(raw[last + 1:]))
    if POINTER_AR.search(matn) or POINTER_EN.search(english):
        why['none: points at another narration'] += 1
        return NONE
    if RULING_AR.search(matn) or RULING_EN.search(english):
        why['none: the Sunnah, an order or the Prophet\'s time'] += 1
        return NONE
    if slug in NO_ATHAR:
        why['none: an unraised row of the Musnad'] += 1
        return NONE
    tops = {path[0].narrator if path and path[0].narrator else None for path in trees.paths(parsed)}
    found = {generation.get(n) if n else None for n in tops}
    if found == {1}:
        why['mawqoof'] += 1
        return MAWQOOF
    if found == {2}:
        if (names_a_companion(keys[last + 1:], companions) or HONORIFIC.search(matn) or HONORIFIC_EN.search(english)
                or BARE_ABDULLAH.search(matn)):
            why['none: a Successor\'s row naming a Companion'] += 1
            return NONE
        why['maqtoo'] += 1
        return MAQTOO
    why['none: the top narrator\'s generation is unknown'] += 1
    return NONE


def main():
    chain_rows, _ = trees.read_chains()
    generation, companions = generations(chain_rows)
    why = Counter()
    books = []
    placed = {}
    for slug in trees.SLUGS:
        shelf = Hadith(slug)
        values = []
        for index, row in enumerate(shelf.rows):
            value = classify(slug, shelf.item(index), chain_rows.get((slug, row.idInBook)), generation, companions, why)
            values.append(value)
            placed[(slug, row.idInBook)] = (index, value)
        books.append((slug, values))
    for key, expected in CHECKED.items():
        assert placed[key][1] == expected, (key, placed[key][1], expected)

    header = b'HAT1' + struct.pack('<B', len(books))
    table_size = sum(1 + len(slug.encode()) + 8 for slug, _ in books)
    start = len(header) + table_size
    table, bits = b'', b''
    for slug, values in books:
        packed = bytearray((len(values) + 3) // 4)
        for row, value in enumerate(values):
            packed[row // 4] |= value << ((row % 4) * 2)
        table += struct.pack('<B', len(slug.encode())) + slug.encode() + struct.pack('<II', len(values), start + len(bits))
        bits += bytes(packed)
    data = header + table + bits
    OUT.write_bytes(data)

    # Read back as the app does.
    read = OUT.read_bytes()
    at = 5
    for slug, values in books:
        length = read[at]
        assert read[at + 1:at + 1 + length].decode() == slug
        rows, begin = struct.unpack_from('<II', read, at + 1 + length)
        at += 1 + length + 8
        assert rows == len(values)
        assert all((read[begin + r // 4] >> ((r % 4) * 2)) & 3 == v for r, v in enumerate(values)), slug

    totals = Counter(v for _, values in books for v in values)
    rows = sum(totals.values())
    print(f'{OUT.relative_to(ROOT)}: {rows} rows in {len(books)} books, {len(data)} bytes, read back and verified')
    print(f'   marfoo {totals[MARFOO]}, mawqoof {totals[MAWQOOF]}, maqtoo {totals[MAQTOO]}, unplaced {totals[NONE]}; '
          f'{sum(1 for g in generation.values() if g == 1)} Companions and {sum(1 for g in generation.values() if g == 2)} '
          'later narrators told apart by the chains')
    for reason, count in why.most_common():
        print(f'   {count:6d}  {reason}')

    if '--audit' in sys.argv:
        kind = {'marfoo': MARFOO, 'mawqoof': MAWQOOF, 'maqtoo': MAQTOO, 'none': NONE}[sys.argv[sys.argv.index('--audit') + 1]]
        count = int(sys.argv[sys.argv.index('--audit') + 2])
        pool = sorted(key for key, (_, value) in placed.items() if value == kind)
        shelves = {}
        for slug, id_in_book in random.Random(7).sample(pool, min(count, len(pool))):
            shelf = shelves.setdefault(slug, None) or Hadith(slug)
            shelves[slug] = shelf
            item = shelf.item(placed[(slug, id_in_book)][0])
            print(f'-- {slug}:{id_in_book} | {((item.narrator or "") + " " + (item.text or "")).strip()[:140]}'
                  f' | {fold(item.arabic)[-120:]}'.replace('\n', ' '))
        return

    # Samples: the checked rows, then a spread of each kind, for the tests.
    rng = random.Random(29)
    picks = dict(CHECKED)
    for kind in (MARFOO, MAWQOOF, MAQTOO, NONE):
        pool = sorted(key for key, (_, value) in placed.items() if value == kind and key not in picks)
        for key in rng.sample(pool, 8):
            picks[key] = kind
    lines = ['// Generated by Scripts/build_hadith_attribution.py: do not edit.',
             '// The rows HadithAttribution.bin must place as the script did, and each book\'s row count.',
             '',
             'enum HadithAttributionSamples {',
             '    /// (slug, idInBook, 0 unplaced, 1 marfoo, 2 mawqoof, 3 maqtoo)',
             '    static let rows: [(slug: String, idInBook: Int, kind: Int)] = [']
    for (slug, id_in_book), kind in sorted(picks.items()):
        lines.append(f'        ("{slug}", {id_in_book}, {kind}),')
    lines += ['    ]', '',
              '    static let rowCounts: [String: Int] = [']
    for slug, values in books:
        lines.append(f'        "{slug}": {len(values)},')
    lines += ['    ]', '',
              f'    static let totals: [Int] = [{totals[NONE]}, {totals[MARFOO]}, {totals[MAWQOOF]}, {totals[MAQTOO]}]',
              '}', '']
    SAMPLES.write_text('\n'.join(lines))
    print(f'{SAMPLES.relative_to(ROOT)} written ({len(picks)} rows)')


if __name__ == '__main__':
    main()
