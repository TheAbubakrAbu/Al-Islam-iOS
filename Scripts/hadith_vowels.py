#!/usr/bin/env python3
"""The vowels of the hadith books' Arabic, where the edition the app ships was printed without them.

Riyad as-Salihin came with none at all, and nearly every other book with its blessings bare ("صلى الله عليه
وسلم", "رضي الله عنه") and a scatter of bare words. Two sources put them back, both kept here so a pack built
again from Hadith-JSON-Engine gets the same vowels:

  * `bless`: the blessings, one rule for every book.
  * Scripts/hadith_vowels/<slug>.txt: the words, written out. `riyad_assalihin.txt` holds each hadith in full,
    to be read and corrected as a book ("<number in the book><TAB><text>"); the others list the words alone
    ("<number><TAB><word index>=<word> ..."). A vowel is corrected in these files, never in a pack.

Only marks are added. A letter, a space, a mark of punctuation or a vowel the edition prints is never changed,
which `vowelled` checks for every hadith: the chains, the quotations and the search all point at those words by
place. No sukoon is written, as everywhere in the app. The footnotes of Bulugh al-Maram's modern editor stay as he
printed them: they are references, not hadith.

Where the words came from is in Docs/Product/Transliteration Design.md, section 8. Run through
Scripts/transliteration_marks.py --packs.
"""
import pathlib
import re

HERE = pathlib.Path(__file__).resolve().parent
WORDS = HERE / 'hadith_vowels'

MARKS = '\u064b-\u0652\u0670'
LETTERS = '\u0621-\u063a\u0641-\u064a\u0671'
WORD = re.compile(f'[{LETTERS}][{LETTERS}{MARKS}\u0640]*')
BLESSING_WORDS = {
    'صلى': 'صَلَّى', 'صلي': 'صَلَّي', 'الله': 'اللَّهُ', 'عليه': 'عَلَيهِ', 'عليهم': 'عَلَيهِم', 'عليهما': 'عَلَيهِمَا',
    'وسلم': 'وَسَلَّمَ', 'سلم': 'سَلَّمَ', 'و': 'وَ', 'وآله': 'وَآلِهِ', 'وعلى': 'وَعَلَى', 'آله': 'آلِهِ', 'رضى': 'رَضِىَ', 'رضي': 'رَضِيَ',
    'تعالى': 'تَعَالَى', 'عنه': 'عَنهُ', 'عنها': 'عَنهَا', 'عنهما': 'عَنهُمَا', 'عنهم': 'عَنهُم', 'عنهن': 'عَنهُنَّ',
}
ALONE, END = f'(?<![{LETTERS}{MARKS}])', f'(?![{LETTERS}{MARKS}])'
BLESSINGS = [
    re.compile(ALONE + r'(?:صلى|صلي)\s+الله\s+(?:عليهما|عليهم|عليه)(?:\s+(?:وآله|وعلى\s+آله))?(?:\s*(?:وسلم|و\s+سلم))?' + END),
    re.compile(ALONE + r'(?:رضى|رضي)\s+الله(?:\s+تعالى)?\s+(?:عنهما|عنهم|عنهن|عنها|عنه)' + END),
]
# Where the editor's footnotes begin in Bulugh al-Maram: a note's number between right-to-left marks.
FOOTNOTES = {'bulugh_almaram': re.compile('\u200f\\d+ ?\u200f?-')}


def bare(text):
    return re.sub(f'[{MARKS}]', '', text)


def bless(text):
    for phrase in BLESSINGS:
        text = phrase.sub(lambda found: WORD.sub(lambda word: BLESSING_WORDS[word.group(0)], found.group(0)), text)
    return text


def written(slug):
    """{number in the book: its text, or {word index: word}}"""
    path = WORDS / f'{slug}.txt'
    out = {}
    for line in path.read_text(encoding='utf-8').splitlines() if path.exists() else []:
        if not line or line.startswith('#'):
            continue
        number, text = line.split('\t', 1)
        pairs = re.findall(r'(\d+)=(\S+)', text)
        out[int(number)] = {int(index): word for index, word in pairs} if pairs else text.replace('\\n', '\n')
    return out


def vowelled(slug, number, text, words):
    """A hadith's Arabic with its vowels. `words`: `written(slug)`."""
    own = words.get(number)
    if isinstance(own, str):
        result = own
    else:
        notes = FOOTNOTES[slug].search(text) if slug in FOOTNOTES else None
        body, rest = (text[:notes.start()], text[notes.start():]) if notes else (text, '')
        body = bless(body)
        if own:
            found = list(WORD.finditer(body))
            for index in sorted(own, reverse=True):
                body = body[:found[index].start()] + own[index] + body[found[index].end():]
        result = body + rest
    if bare(result) != bare(text):
        raise ValueError(f'{slug} {number}: the vowels were written for another text')
    return result
