#!/usr/bin/env python3
"""A fully vocalised Arabic name in the app's marked letters: ʿAbdullāh ibn Masʿūd, az-Zuhrī, Abū Hurayrah.

The same reading as Scripts/arabic_translit.py (the case ending dropped, the article assimilated), written
in the letters of Docs/Product/Transliteration Design.md: a long vowel is said to be long (ā ī ū), ح ص ض ط ظ
take their dot, ع is ʿ and ء is ʾ. `plain(marked(name))` is the plain spelling again, which is how
Scripts/transliteration_marks.py --packs checks each name against the one the pack had.

    python3 Scripts/arabic_translit_marks.py "عَبْدِ اللَّهِ بْنِ مَسْعُودٍ"
"""
import sys

import arabic_translit as T

CONSONANTS = dict(T.CONSONANTS)
CONSONANTS.update({'ح': 'ḥ', 'ص': 'ṣ', 'ض': 'ḍ', 'ط': 'ṭ', 'ظ': 'ẓ', 'ع': 'ʿ'})
WORDS = {
    'بن': 'ibn', 'ابن': 'ibn', 'بنت': 'bint', 'ابنه': 'ibnah', 'ابو': 'Abū', 'ابي': 'Abū', 'ابا': 'Abū',
    'ام': 'Umm', 'الله': 'Allāh', 'مولي': 'mawlā', 'عبد': 'ʿAbd',
}
OVERRIDES = {
    'عمرو': 'ʿAmr', 'داود': 'Dāwūd', 'داوود': 'Dāwūd', 'طاوس': 'Ṭāwūs', 'موسي': 'Mūsā', 'عيسي': 'ʿĪsā',
    'يحيي': 'Yaḥyā', 'اسماعيل': 'Ismāʿīl', 'ابراهيم': 'Ibrāhīm', 'اسحاق': 'Isḥāq', 'اسحق': 'Isḥāq',
    'سليمان': 'Sulaymān', 'هارون': 'Hārūn', 'الرحمن': 'ar-Raḥmān', 'عائشه': 'ʿĀʾishah', 'الزهري': 'az-Zuhrī',
    'المؤمنين': 'al-Muʾminīn', 'عبيد': 'ʿUbayd', 'عبيده': 'ʿUbaydah', 'الخطاب': 'al-Khaṭṭāb', 'النبي': 'an-Nabī',
    'رسول': 'Rasūl', 'هريره': 'Hurayrah',
}
LONG = {'a': 'ā', 'i': 'ī', 'u': 'ū'}
PLAIN = str.maketrans({'ā': 'a', 'ī': 'i', 'ū': 'u', 'ḥ': 'h', 'ṣ': 's', 'ḍ': 'd', 'ṭ': 't', 'ẓ': 'z', 'Ā': 'A', 'Ī': 'I',
                       'Ū': 'U', 'Ḥ': 'H', 'Ṣ': 'S', 'Ḍ': 'D', 'Ṭ': 'T', 'Ẓ': 'Z', 'ʿ': "", 'ʾ': "", "'": ""})


def plain(text):
    return text.translate(PLAIN)


def capitalise(text):
    for index, ch in enumerate(text):
        if ch.isalpha() and ch not in 'ʿʾ':
            return text[:index] + ch.upper() + text[index + 1:]
    return text


def word(name, after_ibn=False, first=False, before_ibn=False):
    sk = T.skeleton(name)
    if sk in OVERRIDES:
        return OVERRIDES[sk]
    if sk == 'ابي' and (before_ibn or T.DAMMA in dict(T.units(name)).get('أ', ())):
        return 'Ubayy'
    if sk in WORDS:
        out = WORDS[sk]
        if out == 'Abū' and after_ibn:
            out = 'Abī'
        return capitalise(out) if out in ('ibn', 'bint', 'mawlā') and first else out
    parts = T.units(name)
    if not parts:
        return ''
    if len(parts) > 1 and parts[-1][0] == T.ALEF and parts[-2][1] & {T.FATHATAN}:
        parts = parts[:-1]
    parts[-1] = (parts[-1][0], {m for m in parts[-1][1] if m not in T.SHORT})
    prefix, start = '', 0
    if len(parts) > 2 and parts[0][0] in (T.ALEF, T.ALEF_WASL) and parts[1][0] == 'ل' and not T.vowel_of(parts[1][1]):
        letter, marks = parts[2]
        if letter in T.SUN and T.SHADDA in marks:
            prefix = 'a' + CONSONANTS[letter] + '-'
            parts[2] = (letter, marks - {T.SHADDA})
        else:
            prefix = 'al-'
        start = 2
    out, previous = [], None

    def lengthen(vowel):
        """The short vowel just written is the long one's: "a" and an alef are one ā."""
        nonlocal previous
        if previous == vowel and out and out[-1] == vowel:
            out[-1] = LONG[vowel]
        elif previous != LONG[vowel]:
            out.append(LONG[vowel])
        previous = LONG[vowel]

    for index in range(start, len(parts)):
        letter, marks = parts[index]
        vowel = T.vowel_of(marks)
        is_first, is_last, doubled = index == start, index == len(parts) - 1, T.SHADDA in marks
        if letter in T.HAMZAS:
            if is_first:
                if letter == 'آ':
                    out.append('ā'); previous = 'ā'
                else:
                    out.append(vowel or T.HAMZAS[letter] or 'a'); previous = out[-1]
            else:
                out.append('ʾ')
                previous = None
                if letter == 'آ':
                    out.append('ā'); previous = 'ā'
                elif vowel:
                    out.append(vowel); previous = vowel
            continue
        if letter in (T.ALEF, T.ALEF_WASL):
            if is_first:
                out.append(vowel or 'i'); previous = out[-1]
            elif previous != 'ā':
                lengthen('a')
            continue
        if letter == T.ALEF_MAQSURAH:
            if previous != 'ā':
                lengthen('a')
            continue
        if letter == T.TA_MARBUTA:
            if is_last:
                out.append('h' if previous in ('a', 'ā') else 'ah')
            else:
                out.append('t' + (vowel or ''))
            previous = vowel
            continue
        if T.DAGGER in marks:
            vowel = None
        if letter == T.WAW and not vowel and not doubled and T.DAGGER not in marks:
            if previous == 'u':
                lengthen('u')
            elif previous != 'ū':
                out.append('w'); previous = None
            continue
        if letter == T.YA and not vowel and not doubled and T.DAGGER not in marks:
            if previous == 'i':
                lengthen('i')
            elif previous != 'ī':
                out.append('y'); previous = None
            continue
        if letter == T.YA and doubled and is_last:
            # the nisbah and the last of ʿAlī: one long ī
            if previous == 'i':
                lengthen('i')
            elif previous == 'a':
                out.append('yy'); previous = None
            else:
                out.append('ī'); previous = 'ī'
            continue
        consonant = CONSONANTS.get(letter, '')
        if not consonant:
            continue
        out.append(consonant * (2 if doubled else 1))
        if T.DAGGER in marks:
            out.append('ā'); previous = 'ā'
        elif vowel:
            out.append(vowel); previous = vowel
        else:
            previous = None
    return prefix + capitalise(''.join(out))


def marked(name):
    words, out, index = name.split(), [], 0
    while index < len(words):
        sk = T.skeleton(words[index])
        after_ibn = bool(out) and out[-1].lower() in ('ibn', 'bint')
        if sk in ('عبد', 'عبيد') and index + 1 < len(words):
            following = T.skeleton(words[index + 1])
            if following == 'الله':
                out.append('ʿAbdullāh' if sk == 'عبد' else 'ʿUbaydullāh')
                index += 2
                continue
            if sk == 'عبد' and following.startswith('ال'):
                out += ['ʿAbd', word(words[index + 1])]
                index += 2
                continue
        before_ibn = index + 1 < len(words) and T.skeleton(words[index + 1]) == 'بن'
        part = word(words[index], after_ibn=after_ibn, first=not out, before_ibn=before_ibn)
        if part == 'ibn' and out and out[-1].lower() == 'mawlā':
            part = 'Ibn'
        out.append(part)
        index += 1
    return ' '.join(part for part in out if part)


if __name__ == '__main__':
    for argument in sys.argv[1:]:
        print(marked(argument))
