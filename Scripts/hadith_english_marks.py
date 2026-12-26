#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""The Arabic names and words in the English of the hadiths, written with their marks (2026-12-25).

"Narrated Abu Sa'id al-Khudri" is drawn "Narrated Abū Saʿīd al-Khudrī". Abu asked for it on 2026-12-25; until then
the English of the hadiths was left as published.

MARKS ONLY. The translator's letters stay: "Huraira" does not become "Hurayrah". So the search text of a hadith
(which drops the marks), the number of words in it (what quotations and links count) and every other index stay as
they are. `check` holds every text to that.

Where the marks come from: the hadith's own Arabic, which carries all its vowels. Each word of it is spelled out in
Library of Congress letters (`units`), the Latin word is laid over it (`align`), and the marks move across. So Ḥusain
and Ḥuṣain, ʿĀmir and Amīr, Ṣaʿb and Sabʿ are told apart by the hadith they stand in. After that:

* `hadith_english_marks.json`, the usual spelling of 3,160 words, for a name the hadith's Arabic does not have. It was
  counted over all twenty books by `--learn`, and read.
* `FIXED`: words settled by hand; a `*` says only the hadith's own Arabic may decide.
* `PLAIN`: what the app writes without marks (Allah, Islam, Muslim, Quran, hadith, Makkah, Madinah, the prayers), and
  English words whose letters happen to fit an Arabic one.
* `NAMES`, `LOWER`: the words of the English dictionary that are Arabic here, with a capital or without.
* `context`: the few whose neighbours decide ("one rakʿat", "two rakʿāt"; ʿImrān ibn Ḥuṣain).
* A word with its long vowels written out (Sa'eed, wudoo') gets its ʿ and ʾ and nothing else.
* What none of these know stays as it was.

    python3 Scripts/hadith_english_marks.py --show bukhari 1      # one hadith, before and after
    python3 Scripts/hadith_english_marks.py --report              # what a run would still change, about a minute
    python3 Scripts/hadith_english_marks.py --learn               # counts the usual spellings again
    python3 Scripts/transliteration_marks.py --packs              # writes the packs (transliteration_packs.hadith_books)

It runs after `hadith_english_signs.py`, in the same step. `heading` does the same for the headings inside the chapters
(`build_hadith_chapter_headings.py`).
"""
import collections
import functools
import json
import multiprocessing
import re
import sys
import unicodedata
from pathlib import Path

HERE = Path(__file__).resolve().parent
USUAL = HERE / 'hadith_english_marks.json'

# ---------------------------------------------------------------- an Arabic word in Latin letters

Q = "'’‘ʿʾ`ʼ"
SUN = set('تثدذرزسشصضطظلن')
SOUND = dict(zip('بتثجحخدذرزسشصضطظعغفقكلمنهوي', 'b t th j ḥ kh d dh r z s sh ṣ ḍ ṭ ẓ ʿ gh f q k l m n h w y'.split()))
VOWEL = {'\u064e': 'a', '\u0650': 'i', '\u064f': 'u'}
TANWEEN = {'\u064b': 'a', '\u064d': 'i', '\u064c': 'u'}
SHADDA, SUKUN = '\u0651', '\u0652'
MARKS = set(VOWEL) | set(TANWEEN) | {SHADDA, SUKUN}
DAGGER = {'الرحمن': 'الرحمان', 'رحمن': 'رحمان', 'هذا': 'هاذا', 'هذه': 'هاذه', 'ذلك': 'ذالك', 'ذلكم': 'ذالكم', 'كذلك': 'كذالك', 'لكن': 'لاكن', 'اله': 'الاه',
          'هؤلاء': 'هاؤلاء', 'داود': 'داوود', 'طاوس': 'طاووس', 'السموات': 'السماوات', 'الهي': 'الاهي', 'اسحق': 'اسحاق', 'معوية': 'معاوية', 'هرون': 'هارون', 'لله': 'للاه', 'الله': 'اللاه', 'اللهم': 'اللاهم', 'الهنا': 'الاهنا', 'الهه': 'الاهه', 'ياسين': 'ياسين', 'طه': 'طاها'}
BARE = str.maketrans('أإآٱىؤئ', 'ااااايي')
def letters(word):
    """[(letter, shadda, vowel, tanween)]"""
    word = unicodedata.normalize('NFC', word).replace('ـ', '').replace('\u0670', 'ا').replace('ٱ', 'ا')
    out = []
    for c in word:
        if c in MARKS:
            if not out: continue
            l = out[-1]
            if c == SHADDA: l[1] = True
            elif c == SUKUN: l[2] = ''
            elif c in VOWEL: l[2] = VOWEL[c]
            else: l[3] = TANWEEN[c]
        elif '\u0621' <= c <= '\u064a': out.append([c, False, None, None])
    return out
def dagger(ls):
    bare = ''.join(l[0] for l in ls).translate(BARE)
    for k, v in DAGGER.items():
        for pre in ('', 'و', 'ف', 'ب', 'ل', 'ك'):
            if bare == pre + k:
                out, i = [], 0
                src = list(ls)
                full = pre + v
                for ch in full:
                    if i < len(src) and src[i][0].translate(BARE) == ch: out.append(src[i]); i += 1
                    else:
                        if out and ch == 'ا': out[-1] = [out[-1][0], out[-1][1], 'a', None]
                        if out and ch == 'و': out[-1] = [out[-1][0], out[-1][1], 'u', None]
                        out.append([ch, False, None, None])
                return out if i == len(src) else ls
    return ls
# units: ('c', sound, doubled) ('v', a|i|u, long) ('d', 'aw'|'ay') ('t',) taa marbuta  ('n', vowel) tanween ('?',) unknown vowel ; last short vowel ('e', v)
def units(ls, initial=True):
    bare = ''.join(l[0] for l in ls)
    if bare in ('عمرو', 'وعمرو', 'لعمرو', 'بعمرو', 'فعمرو', 'كعمرو'): ls = ls[:-1]           # ʿAmr is written with a silent wāw
    out = []; n = len(ls); i = 0
    while i < n:
        c, sh, v, tan = ls[i]; last = i == n - 1
        nxt = ls[i + 1] if not last else None
        prev = out[-1] if out else None
        if c == 'ا' and i == 1 and ls[0][0] in 'وفبلك' and nxt and (nxt[2] == '' or (nxt[2] is None and not nxt[3] and i + 1 < n - 1 and ls[0][0] in 'وف') or (nxt[0] == 'ل' and nxt[2] is None and n > 3) or (nxt[1] and ls[0][0] in 'وف')):
            i += 1; continue                                  # wa-jʿal, wa-llāhu: the joining alif is silent
        if c in 'اى':
            if not out and initial:
                if v: out.append(('v', v, False))
                else: out.append(('?',))
            elif prev and prev[0] == 'v' and prev[1] == 'a': out[-1] = ('v', 'a', True)
            elif prev and prev[0] == 'n': pass
            elif prev and prev[0] == 'v' and prev[1] == 'u' and last: pass     # -ū + silent alif
            elif prev and prev == ('v', 'u', True): pass
            elif prev and prev[0] in 'c?': 
                if prev[0] == '?': out.pop()
                out.append(('v', 'a', True))
            i += 1; continue
        if c == 'آ':
            if out: out.append(('c', 'ʾ', False))
            out.append(('v', 'a', True)); i += 1; continue
        if c == 'ة':
            out.append(('t',)); 
            if v or tan: out.append(('e', v or tan, bool(tan)))
            i += 1; continue
        if c == 'و' and not sh and not v and not tan and prev:
            if prev[0] == 'v' and prev[1] == 'u': out[-1] = ('v', 'u', True); i += 1; continue
            if prev[0] == 'v' and prev[1] == 'a' and not prev[2]: out[-1] = ('d', 'aw'); i += 1; continue
            if prev[0] == '?': out[-1] = ('v', 'u', True); i += 1; continue
        if c == 'ي' and not sh and not v and not tan and prev:
            if prev[0] == 'v' and prev[1] == 'i': out[-1] = ('v', 'i', True); i += 1; continue
            if prev[0] == 'v' and prev[1] == 'a' and not prev[2]: out[-1] = ('d', 'ay'); i += 1; continue
            if prev[0] == '?': out[-1] = ('v', 'i', True); i += 1; continue
        if c == 'ي' and sh and last and prev and prev[0] == 'v' and prev[1] == 'i':
            out[-1] = ('v', 'i', True)
            if v or tan: out.append(('e', v or tan, bool(tan)))
            i += 1; continue
        if c in 'أإءؤئ':
            if out: out.append(('c', 'ʾ', sh))
        else: out.append(('c', SOUND[c], sh))
        if tan: out.append(('e', tan, True))
        elif v: out.append(('e', v, False) if last else ('v', v, False))
        elif v is None and not last: out.append(('?',))
        i += 1
    return tuple(out)
CLASS = {'kh': 'x', 'gh': 'g', 'sh': 'S', 'th': 'T', 'dh': 'z', 'ḥ': 'h', 'ṣ': 's', 'ḍ': 'd', 'ṭ': 't', 'ẓ': 'z', 'q': 'k'}
def ukeys(us):
    keys = {''}
    body = list(us)
    while body and body[-1][0] == 'e': body.pop()
    for i, u in enumerate(body):
        if u[0] == 'c':
            s = u[1]
            if s in 'ʿʾwy': continue
            opts = [CLASS.get(s, s)]
            if s == 'ḍ': opts.append('z')
            if s == 'dh': opts.append('d')
            if s == 'ẓ': opts.append('d')
            if s == 'th': opts.append('t')
            keys = {k + o for k in keys for o in opts}
        elif u[0] == 't':
            keys = {k + o for k in keys for o in ('', 't')}
    out = set()
    for k in keys:
        k = re.sub(r'(.)\1+', r'\1', k)
        out.add(k[:-1] if k.endswith('h') and len(k) > 1 else k)
    return out
@functools.lru_cache(100000)
def lkeys(w):
    w = re.sub(f'[{Q}\\-]', '', plain(w).lower())
    whole = lkey(w.replace('kh', 'x').replace('gh', 'g').replace('sh', 'S').replace('th', 'T').replace('dh', 'z').replace('ph', 'f'))
    keys = {whole}
    for pair in ('kh', 'gh', 'sh', 'th', 'dh'):              # Ishaq, Adham: two letters, not one
        if pair in w[:-1]:
            v = w.replace(pair, pair[0] + '|' + pair[1])
            keys.add(lkey(v.replace('kh', 'x').replace('gh', 'g').replace('sh', 'S').replace('th', 'T').replace('dh', 'z').replace('|', '')))
    return tuple(keys)
def lkey(w):
    w = w.replace('v', 'w').replace('q', 'k').replace('c', 'k').replace('p', 'b')
    w = re.sub('[aeiouwy]', '', w)
    w = re.sub(r'(.)\1+', r'\1', w)
    return w[:-1] if w.endswith('h') and len(w) > 1 else w
def plain(w):
    return ''.join(c for c in unicodedata.normalize('NFD', w) if not unicodedata.combining(c))
CONS = {'b': ('b',), 't': ('t',), 'th': ('th',), 'j': ('j', 'dj'), 'ḥ': ('h',), 'kh': ('kh',), 'd': ('d',), 'dh': ('dh', 'z', 'd', 'th'), 'r': ('r',), 'z': ('z',), 's': ('s',),
        'sh': ('sh',), 'ṣ': ('s',), 'ḍ': ('d', 'dh', 'z'), 'ṭ': ('t',), 'ẓ': ('z', 'dh', 'd'), 'gh': ('gh', 'g'), 'f': ('f', 'ph'), 'q': ('q', 'k'), 'k': ('k', 'c'), 'l': ('l',), 'm': ('m',),
        'n': ('n',), 'h': ('h',), 'w': ('w', 'v'), 'y': ('y', 'i')}
UP = {'h': 'ḥ', 's': 'ṣ', 'd': 'ḍ', 't': 'ṭ', 'z': 'ẓ'}
LONG = {'a': 'ā', 'i': 'ī', 'u': 'ū'}
INF = 99.0
@functools.lru_cache(400000)
def align(w, us):
    """The least cost of reading the Latin word `w` (lower case, ' for any sign) as `us`; `w` with the marks; and the
    word in the app's own letters (hurayrah for huraira), an ending the translator wrote or left out as he had it."""
    n, m = len(w), len(us)
    @functools.lru_cache(None)
    def go(i, j):
        if j == m: return (0.0, '', '') if i == n else (INF, '', '')
        if w[i:i + 1] == '-':
            c, rest, own = go(i + 1, j)
            return c, '-' + rest, '-' + own
        u = us[j]; best = (INF, '', '')
        def take(cost, k, out, spelled):
            nonlocal best
            if cost >= best[0]: return
            c, rest, own = go(k, j + 1)
            if cost + c < best[0]: best = (cost + c, out + rest, spelled + own)
        t = u[0]
        rest_ends = all(x[0] == 'e' for x in us[j + 1:])
        if t == 'c':
            s = u[1]
            if s in 'ʿʾ':
                if w[i:i + 1] == "'": take(0, i + 1, s, s * (2 if u[2] and s == 'ʿ' else 1))
                take(0.2 if i == 0 else 0.3, i, s, s * (2 if u[2] and s == 'ʿ' else 1))
            else:
                if u[2] and s in 'wy' and w.startswith('uw' if s == 'w' else 'iy', i):                # Auwal; Umaiya, Musaiyab
                    extra = 1 if w[i + 2:i + 3] == s else 0
                    take(0.05, i + 2 + extra, w[i:i + 2 + extra], s * 2)
                for k, sp in enumerate(CONS[s]):
                    if w.startswith(sp, i):
                        out = UP[sp] if s in ('ḥ', 'ṣ', 'ḍ', 'ṭ', 'ẓ') and k == 0 else sp
                        base = 0.0 if k == 0 else 0.25
                        L = len(sp)
                        double = w.startswith(sp, i + L)
                        whole = s * (2 if u[2] else 1)
                        if u[2]:
                            if double: take(base, i + 2 * L, out * 2, whole)
                            take(base + (0.0 if L == 2 else 0.2), i + L, out, whole)
                        else:
                            take(base, i + L, out, whole)
                            if double: take(base + 0.4, i + 2 * L, out * 2, whole)
        elif t == 'v':
            v, long = u[1], u[2]
            near = {'a': 'ae', 'i': 'iey', 'u': 'uo'}[v]
            c = w[i:i + 1]
            whole = LONG[v] if long else v
            if c and c in near:
                out = LONG[v] if long and c == v else c
                cost = 0.0 if c == v else 0.1 if c != 'y' else 0.5
                take(cost, i + 1, out, whole)
                if w[i + 1:i + 2] == c or w[i:i + 2] in ('ou', 'ei', 'ie'): take(cost if long else cost + 0.8, i + 2, w[i:i + 2], whole)
                if v == 'i' and long and w[i:i + 2] == 'iy': take(0.1, i + 2, 'iy', whole)
            elif c and c in 'aeiou': take(0.9 if not long else 1.4, i + 1, c, whole)
            if not long: take(0.7, i, '', whole)
        elif t == 'd':
            for k, sp in enumerate(('au', 'aw', 'ow', 'o', 'ou') if u[1] == 'aw' else ('ai', 'ay', 'ei', 'ey', 'e')):
                if w.startswith(sp, i): take(0.0 if k < 2 else 0.2, i + len(sp), sp, u[1])
            if w[i:i + 3] in ('aiy', 'auw'): take(0.1, i + 3, w[i:i + 3], u[1])
        elif t == 't':
            if i > 0:
                if w[i:i + 1] == 'h': take(0.0, i + 1, 'h', 'h')
                if w[i:i + 1] == 't': take(0.1 if rest_ends else 0.6, i + 1, 't', 't')
                take(0.05, i, '', 'h')
        elif t == 'e':
            take(0.0, i, '', '')
            v = u[1]; c = w[i:i + 1]
            if c and c in {'a': 'ae', 'i': 'ie', 'u': 'uo'}[v]:
                take(0.1, i + 1, c, v)
                if u[2] and w[i + 1:i + 2] == 'n': take(0.1, i + 2, w[i:i + 2], v + 'n')
        elif t == '?':
            take(0.0, i, '', '')
            c = w[i:i + 1]
            if c and c in 'aeiou': take(0.15, i + 1, c, {'e': 'i', 'o': 'u'}.get(c, c))
        # a sign the Arabic does not have
        if w[i:i + 1] == "'" and not (t == 'c' and u[1] in 'ʿʾ'):
            c, rest, own = go(i + 1, j)
            if 1.0 + c < best[0]: best = (1.0 + c, "'" + rest, own)
        return best
    return go(0, 0)
AR_WORD = re.compile('[\u0621-\u0652\u0670\u0671]+')
def assimilate(rest):
    """What the article's lām becomes before this word."""
    return SOUND.get(rest[0][0], 'l') if rest and rest[0][0] in SUN else 'l'
@functools.lru_cache(200000)
def readings(word, nxt):
    """Every way the translators read an Arabic word (with the one after it for عبد الله): (keys, units)."""
    ls = dagger(letters(word)); out = []
    if not ls: return ()
    def add(x, initial=True):
        if x:
            us = units(x, initial)
            if us: out.append(us)
    bare = ''.join(l[0] for l in ls)
    add(ls)
    stems = [ls]
    if len(ls) > 2 and bare[0] in 'وفبلك': stems.append(ls[1:]); add(ls[1:])
    if len(ls) > 3 and bare[:2] in ('لل',) : 
        rest = ls[1:]; add([[rest[0][0], False, rest[0][2], rest[0][3]]] + rest[1:]); add(ls[2:])
    for st in stems:
        b = ''.join(l[0] for l in st)
        if b[:2] == 'ال' and len(st) > 3:
            r = [list(x) for x in st[2:]]; r[0][1] = False
            add(r)
            if st[2][0] in 'اأإ' : add(st[2:])
    for ls in stems:
        bare = ''.join(l[0] for l in ls)
        if not (bare.rstrip('اىوي') in ('عبد', 'عبيد') and nxt): continue
        nl = dagger(letters(nxt)); nb = ''.join(l[0] for l in nl)
        if nb[:2] == 'ال' and len(nl) > 3:
            r = [list(x) for x in nl[2:]]; r[0][1] = False
            head = list(units([l if k < len(ls) - 1 else [l[0], l[1], '', None] for k, l in enumerate(ls)]))
            if nb == 'اللاه' or nb == 'الله':
                tail = [('c', 'l', True), ('v', 'a', True), ('c', 'h', False), ('e', 'i', False)]
                for v in 'uia': out.append(tuple(head + [('v', v, False)] + tail))
            else:
                art = assimilate(r); us = list(units(r))
                for a in {art, 'l'}:
                    for v in 'uia': out.append(tuple(head + [('v', v, False), ('c', a, False)] + us))
    return tuple((frozenset(ukeys(u)), u) for u in dict.fromkeys(out))
def index(arabic):
    words = AR_WORD.findall(arabic); table = {}
    for a, b in zip(words, words[1:] + ['']):
        for ks, us in readings(a, b):
            for k in ks: table.setdefault(k, {}).setdefault(us, a)
    return table
def norm(core): return re.sub(f'[{Q}]', "'", plain(core)).lower()
def match(core, table, limit=0.8):
    """[(cost, marked)] of the readings of a Latin word in this hadith's Arabic, best first."""
    w = norm(core); found = {}
    for k in lkeys(core):
      for us, a in table.get(k, {}).items():
        c, out, _ = align(w, us)
        if c <= limit and (out not in found or found[out][0] > c): found[out] = (c, a)
    return sorted((c, o, a) for o, (c, a) in found.items())

# ---------------------------------------------------------------- the words of an English text

L = 'A-Za-zÀ-ɏḀ-ỿ'
CHUNK = re.compile(rf"[{Q}]*[{L}](?:[{L}{Q}\-]*[{L}{Q}])?")
ENG = set(w.strip().lower() for w in open('/usr/share/dict/words'))
ARTICLES = set("al an as ash ar at ath ad adh az el ul ur us ush ut uth ud udh uz un il ir is ish it ith id idh iz in l wal war was wash wat wath wad wadh waz wan bil bir bis bish bit li lil wa bi fi".split())
def english(w):
    w = re.sub("['’]s$", "", w).lower()
    if w in ENG: return True
    for x in ('s', 'es', 'ed', 'ing', 'er', 'ers', 'ly', 'd', 'r', 'ness', 'ies', 'en'):
        if w.endswith(x) and len(w) - len(x) >= 3:
            b = w[:-len(x)]
            if b in ENG or b + 'e' in ENG or (x == 'ies' and b + 'y' in ENG) or (len(b) > 3 and b[-1] == b[-2] and b[:-1] in ENG): return True
    return False
def split(w):
    lead = re.match(f"^[{Q}]*", w).group(); rest = w[len(lead):]
    trail = re.search(f"[{Q}]*$", rest).group(); core = rest[:len(rest) - len(trail)]
    poss = ''
    m = re.search(f"[{Q}]s$", core)
    if m and len(core) > 3: poss = core[m.start():]; core = core[:m.start()]
    return lead, core, poss, trail
def tokens(text):
    for m in CHUNK.finditer(text):
        yield m
def cased(src, dst):
    """The marks of `dst` on the letters of `src`, whose case stays."""
    s = [c for c in src if c not in Q]; out = []; k = 0
    for c in dst:
        if c in "ʿʾ'": out.append(c); continue
        out.append(c.upper() if k < len(s) and s[k].isupper() else c); k += 1
    assert k == len(s), (src, dst)
    return ''.join(out)

def pieces(core, table):
    """The parts of a word that are read on their own: [(offset, text, after_article)]."""
    if '-' not in core: return [(0, core, False)]
    first = core.split('-')[0].strip(Q).lower()
    if first not in ARTICLES and match(core, table): return [(0, core, False)]
    out, at, article = [], 0, False
    for p in core.split('-'):
        if norm(p).strip("'") in ARTICLES: article = True
        elif p.strip(Q): out.append((at, p, article)); article = False
        at += len(p) + 1
    return out

# ---------------------------------------------------------------- read by hand

# reviewed by hand: what the scan alone gets wrong or cannot know
PLAIN = '''israel allah allahs islam islamic muslim muslims quran quranic qurans hadith hadiths hadeeth hadeeths makkah makka makkan makkans madinah madina madinan madinans
medina mecca meccan medinan fajr asr zuhr dhuhr maghrib isha jumuah jumua duha allaah has the then she he him his do some as all it if we no by one on in there how me take
be can make their kill had see day hell tell so too an at am lo two men ii iii iv vi vii viii xi swt raa ra az hadu ad al el dh aj wadd hadi sallallahu diya bare hud?
abu'l abu'z abu'n abu'd abu's abu't abu'r dhu'l dhu'n abi'l wa'l wa'r banu'l bani'l dhin wahi zara sadi qaris'''.replace('hud?', '').split()
QUOTELESS = {"qur'an": 'quran', "qur'anic": 'quranic', "'asr": 'asr', "jumu'ah": 'jumuah', "jumu'a": 'jumua'}
FIXED = {}
for line in '''abu abū; abi abī; aba abā; banu banū; bani banī; abdul ʿabdul; abdur ʿabdur; abdu'r ʿabdu'r; abdu'l ʿabdu'l; abdu'llah ʿabdu'llāh; abdi'llah ʿabdi'llāh; dhu dhū
umra ʿumra?; adhan adhān; idda ʿidda; iddah ʿiddah; ayat *; rak'at *; rakat *; arafat ʿarafāt; i'tikaf iʿtikāf; itikaf iʿtikāf; mawla mawlā; tawus ṭāwūs; adha aḍḥā; riba ribā; aqra aqraʿ
zina zinā; lian liʿān; li'an liʿān; musalla muṣallā; jibra'il jibrāʾīl; fai faiʾ; khalifah khalīfah; khalifa khalīfa; anni ʿannī; husna ḥusnā; ilah ilāh; yarfa yarfaʾ
qadi qāḍī; hasanat ḥasanāt; rak'ah rakʿah; rak'a rakʿa; rak'ahs rakʿahs; rak'as rakʿas; rakas rakʿas; rakah rakʿah; rakahs rakʿahs; rak'ats rakʿāts; daif ḍaʿīf; da'if ḍaʿīf; qirat qīrāṭ; qirats qīrāṭs
hamdulillah ḥamdulillāh; takbir takbīr; takbirs takbīrs; rahmatullah raḥmatullāh; rahmatullahi raḥmatullāhi; qiran qirān; khatayaya khaṭāyāya; alayya ʿalayya; tabi'i tābiʿī; tabi'un tābiʿūn
miswak miswāk; siwak siwāk; haqqun ḥaqqun; muhajirs muhājirs; rasulullah rasūlullāh; rasulillah rasūlillāh; mawaqit mawāqīt; miqat mīqāt; adhans adhāns; salams salāms; baghawi baghawī; tarawih tarāwīḥ
ifadah ifāḍah; ifada ifāḍa; kahin kāhin; kahins kāhins; ai'shah ʿāʾishah; allahummaghfir allāhummaghfir; adhabin ʿadhābin; shari'ah sharīʿah; mu'awwidhatan muʿawwidhatān; tahnik taḥnīk
dhimmi dhimmī; dhimmis dhimmīs; nifas nifās; mishkat mishkāt; sahih ṣaḥīḥ; sahihs ṣaḥīḥs; ifrad ifrād; mushrikun mushrikūn; mushrik mushrik; mu'jam muʿjam; walima walīma; walimah walīmah; mu'adhdhin muʾadhdhin; mu'adhdhins muʾadhdhins
ayats āyāts; talaq ṭalāq; umrahs ʿumrahs; khidr khiḍr; mawlas mawlās; mi'raj miʿrāj; miraj miʿrāj; ids ʿīds; waqi'ah wāqiʿah; dajjal dajjāl; dajjals dajjāls; tahdhib tahdhīb; shaytans shayṭāns; jamarat jamarāt; alaq ʿalaq
mawsul mawṣūl; qiyamah qiyāmah; uman ʿumān; ulama ʿulamāʾ; iqama iqāma; iqamah iqāmah; iqamat iqāmat; iqamahs iqāmahs; maghazi maghāzī; taslim taslīm; suhur suḥūr; khutba khuṭba; khutbah khuṭbah; qirad qirāḍ; tamattu tamattuʿ
ikhlas ikhlāṣ; hayya ḥayya; nasai nasāʾī; nasa'i nasāʾī; nawafil nawāfil; huyayy ḥuyayy; huyai ḥuyai; hasib ḥasīb; isra isrāʾ; tahmid taḥmīd; tasbih tasbīḥ; tahlil tahlīl; mursal mursal; nabidh nabīdh; nabeedh nabeedh; ahadith aḥādīth; isnad isnād
zakat zakāt; zakah zakāh; salat ṣalāt; salah ṣalāh; wudu wuḍūʾ; ghusl ghusl; tawaf ṭawāf; tawafs ṭawāfs; sa'i saʿī; mu'minin muʾminīn; al-mu'minin al-muʾminīn; subhan subḥān; taqwa taqwā; hijab ḥijāb; jihad jihād; imam imām; imams imāms; kafir kāfir; kafirs kāfirs
surah sūrah; sura sūra; surat sūrat; surahs sūrahs; suras sūras; hajj ḥajj; umrah ʿumrah; ramadan ramaḍān; ramadhan ramadhān; ihram iḥrām; muhrim muḥrim; kaba kaʿba; ka'ba kaʿba; ka'bah kaʿbah; kaaba kaaba; izar izār; dubba dubbāʾ; kitab kitāb; mahr mahr; shaitan shaiṭān; shaytan shayṭān; iman īmān
yahya yaḥyā; bukhari bukhārī; al-bukhari al-bukhārī; nafl nafl; qunut qunūt; witr witr; mukatab mukātab; mukataba mukātaba; kitaba kitāba; mudabbar mudabbar; janaba janāba; janabah janābah; istihada istiḥāḍa; istihadah istiḥāḍah; istihadha istiḥādha; kaffara kaffāra; kaffarah kaffārah
fatiha fātiḥa; fatihah fātiḥah; dirham dirham; harura ḥarūrāʾ; qiyam qiyām; muzdalifa muzdalifa; mu'tah muʾtah; i'tidal iʿtidāl; ansar anṣār; ansari anṣārī; du'a duʿāʾ; dua duʿāʾ; du'as duʿāʾs; ta'if ṭāʾif; taif ṭāʾif; insha inshāʾ; mu'allaq muʿallaq; hajjaj ḥajjāj; qurra qurrāʾ
abdul-muttalib ʿabdul-muṭṭalib; hudair ḥuḍair; hudayr ḥuḍayr; naqi naqīʿ; yahud yahūd; sahn ṣaḥn; athir athīr; umairah ʿumairah; umair ʿumair; hamza ḥamza; arsh ʿarsh; ghamidi ghāmidī; jazari jazarī; awana ʿawāna; hashimi hāshimī; kawwa kawwāʾ; waqas waqqāṣ?
taba'i tabaʿī; tabi'in tābiʿīn; khul khulʿ; khul' khulʿ; lahu lahu; laha lahā; baida *; bayda *; rahim *; kibr kibr; fiqh fiqh; sunnah sunnah; bid'ah bidʿah; bid'a bidʿa; hudud ḥudūd; zihar ẓihār; dhihar dhihār; hiba hiba; jizya jizya; ushr ʿushr; mudd mudd; sa's ṣāʿs; sas ṣāʿs
qiyas qiyās; ijma ijmāʿ; ijtihad ijtihād; shahada shahāda; shahadah shahādah; tawhid tawḥīd; tauhid tauḥīd; ummi ummī; siddiq ṣiddīq; faruq fārūq; munafiq munāfiq; munafiqs munāfiqs; munafiqun munāfiqūn; dhikr dhikr; dinar dīnār; hawiyah hāwiyah; hims ḥimṣ; sana ṣanʿāʾ
qari *; sami *; salam *; haram *; amir *; hakim *; hajar *; hira *; rida *; wala *; ala *; safar *; barra *; shahid *; qada *; bid *; salma *; saif *; sariya *; harami *; hal *; ma *; mani *; saba *; sab *; anaq *; halim *; anbari *; hur *; ghazwat *; asabi *; amira *; asiyah *; asiya *; arabi *; mali *; ham *; jar *; ila *; rabbi *; jam *; husna ḥusnā; matar *; tabi *; na'im *; naim *; thani *; yasin *; asad *; sahar *; busra *; sadaqat *; alim *; silah *; zahir *; shafi *; adwa *; sarh *; inna *; anna *; lam *; qat *; saf *; amali *; hasan *; zuhair *; zuhayr *; tariq *; nubaih *; sab'a *; ha *; abd ʿabd; nur nūr'''.replace('\n', ';').split(';'):
    parts = line.split()
    if parts: FIXED[parts[0]] = parts[1]
FIXED = {k: v for k, v in FIXED.items() if '?' not in v}

FIXED.update(dict(x.split() for x in """shai'in shaiʾin; shay'in shayʾin; shai'un shaiʾun; shay'un shayʾun; isti'ab istīʿāb; as'alukal asʾalukal; as'aluka asʾaluka; raka'at rakaʿāt; ju'sham juʿsham; du'a'in duʿāʾin; lu'ai luʾai; lu'ayy luʾayy
mahai'a mahaiʿa; ba'dal baʿdal; su'il suʾil; mu'tim muʿtim; qa'if qāʾif; mu'afiri muʿāfirī; subhana'llah subḥāna'llāh; illa'llah illa'llāh; ja'rana jaʿrāna; mus'ud musʿūd; mastata'tu mastaṭaʿtu; suda'i ṣudāʾī; ma'arib maʾārib
mu'auwidhat muʿauwidhāt; mu'auwidh muʿauwidh; far'ah farʿah; ash'arites ashʿarites; ma'adh maʿādh; sab'u sabʿu; mu'ammil muʾammil; mu'tamar muʾtamar; mu'awwadhatan muʿawwadhatān; mu'awwadhatain muʿawwadhatain; ju'dan juʿdān
ma'qal maʿqal; bai'a baiʿa; bai'ah baiʿah; nafi'an nāfiʿan; shifa'an shifāʾan; mu'minun muʾminūn; mu'minina muʾminīna; hadrat ḥaḍrat; uqiyas ūqiyas; rasulallah rasūlallāh; subhanal subḥānal; masihid masīḥid; kathiran kathīran; nuran nūran
haq ḥaq; halal ḥalāl; muhammadan muḥammadan; muhammadin muḥammadin; ata ʿaṭāʾ; haqq ḥaqq; qaf qāf; fath fatḥ; ka'ab kaʿab; ja'd jaʿd; sa'd saʿd; rahmatallahi raḥmatallāhi; bihamdihi biḥamdihi; mu'awwidhat muʿawwidhāt; dala'il dalāʾil; ta'rikh taʾrīkh; qur'anil qurʾānil; janaza janāza; janazah janāzah; jana'iz janāʾiz; saum ṣaum; yarhamuk yarḥamuk; yarhamukallah yarḥamukallāh; yarhamuka yarḥamuka; ibadillahis ʿibādillāhis; ibadillah ʿibādillāh; ibadillahi ʿibādillāhi; ibadakas ʿibādakas; illahis illāhis; abdus ʿabdus; saidi sāʿidī""".replace("\n", ";").split(";")))
QUOTELESS["qu'ran"] = 'quran'
# words of the English dictionary that are Arabic names here: with a capital (or after the article) only
NAMES = '''abu saidi saum malik abbas anas sa'd sa'id mas'ud musa ansar salat amir hasan adam said ata bani wudu imam surah jihad shu'ba ammar fatima hakim sura khutbah wa'il sham shaitan fitr sa'idi amin masud hamza hammam abbad sad rabi harb dhu amra saum iraq
sha'ban khadir bara walid nadir jam mudar aba shawwal kitab abud ma'bad dubba awn mahdi fatiha wail hakam ala tur dari muharram kafir sharid hadd shaban jami atik ruman hims sam'an sarah shah matta shahid raja wadi kisra sa'b sam hawd abis hums a'la mut'a safar haya himar
imamah hisn ahad wali salma jarrah hud as'ad surad halal mi'rad haud ta'i hanif ma'in saba ma'n khalifa hannad ma'rur hal hubshi farsi matar mabad hurr aliyah sal lut mirad tai zaqqum din nun maliki ushr shuba lat sha'ir mani taha murad tuba ham shama sara duma samh bab
mina surat hajj umrah zakat salah imams surahs suras kafirs sultan hammad ali omar mustafa iman talaq qadi khatib yahya sadiq salim sabir barra qari dar ahmed badr israel anta adi hadi sufi naim jarir hashim talib harith bakr zayd amr asad wars umar uthman khalid hamid majid rashid nasir jafar ja'far karim latif rahim qasim yusuf
safi sauda salman suhail tamim taym thabit usama yazid zainab ziyad lam mim ha ya sad alif ta tabuk hind nahr hira kufa basra najd hijaz tihama tufail mubarak hashimi abraha abyssinia laila layla maryam sinan sirin samra bilal burd rayyan ramadan khazraj ma'ida ma'idah mash'ar ma'shar attar an'am a'war a'ma harmala jumada mannan hamd haqq manus kharaj ba'th hanafi bahr ahwal hashr halal janazah janaza hud zakah sadaqah hijab ihram ayah ayahs sa'i'''.split()
LOWER = '''salat saum salah wudu imam imams jihad surah surahs sura suras surat khutbah khutba kafir kafirs izar kitab dubba din iman qadi talaq zina riba umrah hajj zakat ramadan shaitan ushr halal haram janazah janaza haqq zakah sadaqah hijab sa masjid witr dinar ihram ayah ayahs sa'i duff'''.split()

# ---------------------------------------------------------------- the pass

SIGN = "ʿʾ"
CONTRACTION = re.compile(r"(?i)(?:n['’]t|['’](?:ll|ve|re)|^(?:i|you|he|she|we|they|it|who|that|there|what|how|where)['’](?:d|m)|^['’](?:em|tis))$")
GLUED = re.compile(rf"^(Abu|Abi|Aba|Ibn|Umm|Banu|Bani|Bint)([{Q}]?[A-Z].*)$")
SHORT = {'la': 'lā', 'ya': 'yā', 'ma': 'mā', 'fi': 'fī', 'ala': 'ʿalā', 'ila': 'ilā', 'illa': 'illā', 'wala': 'walā', 'lana': 'lanā', 'ana': 'anā', 'idha': 'idhā', 'hatta': 'ḥattā', 'bima': 'bimā', 'fima': 'fīmā'}
LONGVOWEL = re.compile('aa|ee|oo|ii|uu')
def letters_of(x): return re.sub(f"[{Q}]", '', plain(x)).lower()
def context(low, before, after, cands, core_lower=False):
    """The words whose spelling their neighbours decide."""
    b, a = norm(before[-40:]), norm(after[:40])
    if low in ('husain', 'husayn', 'hussain', 'hussein', 'husein'):
        tail = low[2:]
        if re.search(r"i'?mran (?:b\.?|bin|ibn) (?:al-)?'?$", b): return 'ḥuṣ' + low[3:].replace('s', 'ṣ')
        got = [o for c, o, _ in cands]
        if len(got) == 1: return got[0]
        return low.replace('h', 'ḥ', 1)
    if low in ("rak'at", 'rakat', "rak'ats"):
        if low == "rak'ats": return 'rakʿāts'
        return 'rakʿat' if re.search(r"\b(?:one|a|single|each|first|second|third|fourth|every)\s+$", b) else 'rakʿāt'
    if low == 'sad' and re.search(r"\b(?:surat?h?\)? (?:as-?)?|mim[ -]|prostration in )$", b): return 'ṣād'
    if low == 'ayat': return 'āyat' if re.match(r"[ -](?:al|ul|ur|ar|an|as|at)[ -]", a) else 'āyāt'
    if low == 'amir' and re.match(r"[ -](?:al|ul)[ -]mu'?min", a): return 'amīr'
    if low == 'hakim' and re.match(r" (?:b\.?|bin|ibn) hi[zs]am", a): return 'ḥakīm'
    if low == 'hajar' and re.search(r"\bibn '?$", b): return 'ḥajar'
    if low == 'awana' and any(o == 'āwānā' for _, o, _ in cands) and re.search(r"\bwa '?$", b): return 'āwānā'
    if low == 'sadaqat' and not cands: return 'ṣadaqat'
    if low == 'salam':
        if re.search(r"\b(?:ibn|bin|b\.) '?$", b): return 'salām'
        if re.match(r" (?:ibn|bin|b\.) ", a) and not re.search(r"\babd[ -]?[aiu]?[ls]?[ -]?$", b): return 'salām' if any(o == 'salām' for _, o, _ in cands) else None       # Salm or Sallām, the man
        return None if re.search(r"advance|contract|payment|sale|salaf|\bpaid|instead of", b + a) else 'salām'
    if low == 'hasan' and not cands: return 'ḥasan'
    if low == 'said':
        return 'saʿīd' if re.search(r"\b(?:ibn|bin|b\.|abu|abi) '?$", b) or re.match(r" (?:ibn|bin|b\.) ", a) else None
    if low == 'ali' and not core_lower and not re.match(r" (?:'?i?mran|muhammad|ibrahim)", a): return 'ʿalī'
    if low == 'sallam': return 'sallām' if re.search(r"\b(?:ibn|bin|b\.|abu|abi) '?$", b) or re.match(r" (?:ibn|bin|b\.) ", a) else 'sallam'
    if low == 'rahim' and not cands: return 'raḥīm'
    if low == 'haram' and core_lower and not re.search(r'\bthe $', b): return 'ḥarām'
    if low == 'sham': return 'shām'
    if low == 'mina': return 'minā'
    if low == 'dinar': return 'dīnār' if re.search(r"\b(?:ibn|bin|b\.) '?$", b) else 'dinar'
    if low in ('zakariyya', 'zakariya'): return low[:-1] + 'ā' + ('ʾ' if after[:1] and after[0] in Q else '')
    if low == 'sa': return 'ṣāʿ' if any(o == 'ṣāʿ' for _, o, _ in cands) else None
    return ''
def decide(p, article, before, after, table, rare):
    """The marked spelling of one word (lower case), '' to leave it."""
    core = p.strip(Q); low = norm(core).strip("'")
    if len(low) < 2 or CONTRACTION.search(core) or re.search('[a-z][A-Z]', core): return '', low
    capital = core[0].isupper()
    if low == "qur'an" and before[-2:] == 'l-': return 'qurʾān', low       # the Quran, but al-Qurʾān
    if low in QUOTELESS: return QUOTELESS[low], low
    bare = low.replace("'", '')
    own = re.sub(f"[{Q}]", "'", core.lower())
    if own in RIGHTED: return RIGHTED[own], low
    if low == 'malik' and re.search(r"\babd[ -]?(?:[aiu]l[ -])$", norm(before[-12:])): return 'malik', low
    if low in PLAIN: return low, low
    if MARK.search(core) and core.lower() in SPELLED: return '', low      # written in full already
    ayn = p[:1] in SIGN + "‘'’`" and p[:1] != ''
    en = english(low) or english(bare)
    cands = match(core, table)
    said = context(low, before, after, cands, not capital and not article) if (capital or article or not en or low in ('sa', 'dinar', 'ayat', 'haram', 'salam')) and not (low in ('mina', 'sham') and not capital) else ''
    if said: return said, low
    if said is None: return '', low
    if en:
        if (capital or article) and low not in NAMES or not (capital or article) and low not in LOWER: return '', low
    fixed = FIXED.get(low, '')
    if fixed and fixed != '*': return fixed, low
    if cands:
        best = cands[0]; near = [c for c in cands if c[0] - best[0] < 0.15]
        if len(near) > 1:
            signed = [c for c in near if c[1][0] == 'ʿ'] if p[:1] in "ʿ‘'`" else []
            usual = [c for c in near if c[1] == DEFAULT.get(low)]
            near = signed if len(signed) == 1 else usual if usual else []
            if not near: return '', low
            best = near[0]
        best = (best[0], best[1].replace('-ʾ', '-'), best[2])
        usual = DEFAULT.get(low)
        if usual or fixed == '*' or best[0] <= 0.55:
            if not usual and fixed != '*' and not en and low.islower() and not capital and "'" not in low and rare is not None: rare.append((low, best[1]))
            return best[1], low
        return '', low
    if fixed == '*' : return '', low
    return DEFAULT.get(low, ''), low
# Marks the source itself has wrong or half written, and two it has right against the usual spelling.
RIGHTED = {"kā'b": 'kaʿb', "sā'd": 'saʿd', "yā'lā": 'yaʿlā', 'qatādā': 'qatāda', 'ābī': 'abī', 'īyāḍ': 'ʿiyāḍ', 'quṣṭ': 'qusṭ',
           "nakhā'ī": 'nakhaʿī', 'sulaīmān': 'sulaimān', 'jībreel': 'jibreel', 'wāli': 'wālī', 'mājid': 'mājid', 'āl': 'āl', 'ṣallallāhu': 'ṣallallāhu', 'hādi': 'hādī', 'hādī': 'hādī', 'aṣr': 'ʿaṣr'}
MARK = re.compile('[āīūĀĪŪḥṣḍṭẓḤṢḌṬẒ]')
def kept(core, new):
    """`new` with every mark the translator had written himself: a mark is only ever added."""
    own, out = iter(c for c in core if c not in Q), []
    for c in new:
        if c in SIGN or c in Q or c == '-' or not c.isalpha(): out.append(c); continue
        mine = next((o for o in own if o.isalpha()), c)
        out.append(mine.lower() if MARK.match(mine) and not MARK.match(c) else c)
    return ''.join(out)
PRAYERS_PLAIN = {'asr', 'isha', 'jumuah', 'jumua', 'quran', 'quranic'}
def signs_only(new):
    return ''.join(c if c in SIGN else plain(c) for c in new)
def words_of(text, table):
    """Every word read on its own: its place with the signs round it, and those signs apart from it."""
    out = []
    for m in tokens(text):
        lead, core, poss, trail = split(m.group())
        at, sub = m.start() + len(lead), []
        for off, p, article in pieces(core, table):
            g = GLUED.match(p) if '-' not in p else None
            sub += [(off, g[1], article), (off + len(g[1]), g[2], False)] if g else [(off, p, article)]
        for k, (off, p, article) in enumerate(sub):
            first, last = k == 0 and off == 0, k == len(sub) - 1 and off + len(p) == len(core)
            out.append(dict(start=m.start() if first else at + off, end=m.end() if last else at + off + len(p), p=p, article=article,
                            lead=lead if first else '', poss=poss if last else '', trail=trail if last else '', new='', low=''))
    return out
def marked(arabic, text, log=None, rare=None, table=None, again=False):
    """`text` with the marks of its Arabic names and words."""
    table = index(arabic) if table is None else table
    words = words_of(text, table)
    for w in words:
        w['new'], w['low'] = decide(w['lead'][-1:] + w['p'], w['article'], text[:w['start']], text[w['end'] - len(w['trail']) - len(w['poss']):], table, rare)
    for i, w in enumerate(words):                     # la, ya, ma, fi beside another word of Arabic
        if w['new'] or w['low'] not in SHORT: continue
        for n in (i + 1, i - 1):
            if 0 <= n < len(words):
                o = words[n]; a, b = (w, o) if n > i else (o, w)
                if re.fullmatch(r'[ \-]', text[a['end']:b['start']]) and not english(o['low']) and (o['new'] or MARK.search(o['p']) or o['low'] in SHORT):
                    w['new'] = SHORT[w['low']]; break
    out, at, quoting = [], 0, False
    for w in words:
        gap = text[at:w['start']]
        if re.search(r"[^\w\s(\[“‘:]['’]", gap): quoting = False
        p, new = w['p'], w['new']; core = p.strip(Q)
        lead = w['lead'] + p[:len(p) - len(p.lstrip(Q))]
        tail = p[len(p.rstrip(Q)):] + (w['poss'] or '') + w['trail']
        old = text[w['start']:w['end']]
        if new and letters_of(new) == letters_of(core):
            if LONGVOWEL.search(signs_only(new).lower()): new = signs_only(new)       # Sa'eed, wudoo': the long vowels are written already
            if MARK.search(core) and w['low'] not in PLAIN and (w['low'] not in QUOTELESS or new == 'qurʾān') and re.sub(f"[{Q}]", "'", core.lower()) not in RIGHTED and new != 'malik': new = kept(core, new)
            own = [c for c in core if c in Q]
            word = cased(core, new)
            if "'" in word and own: word = word.replace("'", own[0])
            if lead[-1:] == '‘' and new.startswith('iʿt') and not own: lead = lead[:-1]      # ‘Itikaf
            if new[0] == 'ʿ' and lead:
                if lead[-1] in "'‘’`" and len(lead) == 1 and not w['article'] and OPENS.search(text[:w['start']]): quoting = True
                else: lead = lead[:-1]
            elif lead:
                if new[0] == 'ʾ' and lead[-1] == 'ʾ': lead = lead[:-1]
                if not lead: pass
                elif new == 'āli' and lead[-1] == 'ʿ': lead = lead[:-1]
                if not lead: pass
                elif new != 'qurʾān' and w['low'] in PRAYERS_PLAIN or w['low'].strip("'") in QUOTELESS: lead = lead[:-1]
                elif lead[-1] in "'‘": quoting = True
            if w['low'] == 'sa' and w['poss']: tail = tail[1:]       # two Sa's: the plural of ṣāʿ
            if tail and tail[0] in Q:
                possessive = re.match(f"[{Q}]s", tail)
                closing = quoting and len(tail) == 1 and text[w['end']:w['end'] + 1] in ('', '"', '”')
                if new[-1] in SIGN:
                    if tail[0] in SIGN or not possessive and not closing: tail = tail[1:]
                elif w['low'] == 'isha' and not possessive and not closing: tail = tail[1:]
                if tail and not possessive: quoting = False
            done = lead + word + tail
            if log is not None and done != old: log[(old, done)] = log.get((old, done), 0) + 1
        else:
            if lead and lead[-1] in "'‘": quoting = True
            if tail and not w['poss']: quoting = False
            done = old
        out += [gap, done]; at = w['end']
    said = ''.join(out) + text[at:]
    new = ARTICLE.sub(article, said)
    if log is not None:
        for old, done in zip(said.split(), new.split()):
            if old != done and MARK.sub('', old) == old: log[(old, done)] = log.get((old, done), 0) + 1
    return last(new if new == said or again else marked(arabic, new, log, rare, table, True))      # ʿalā reads its neighbour's marks
# The article before a dotted letter takes the dot too: Aṣ-Ṣafā, aḍ-Ḍaḥḥāk, ʿAbduṣ-Ṣamad.
DOTTED = {'s': 'ṣ', 'd': 'ḍ', 't': 'ṭ', 'z': 'ẓ', 'S': 'Ṣ', 'D': 'Ḍ', 'T': 'Ṭ', 'Z': 'Ẓ'}
ARTICLE = re.compile(rf"([AaUuIi])([sdtzSDTZ])(-[{Q}]?| )(?=([ṣḍṭẓṢḌṬẒ]))")
def article(m):
    named = m[3] != ' ' or re.search(r"\b(?:bin|ibn|b\.|Abū|Abī) $", m.string[max(0, m.start() - 5):m.start()])       # not "as Ṣafwān said"
    return m[1] + DOTTED[m[2]] + m[3] if named and DOTTED[m[2]].lower() == m[4].lower() else m[0]
# Read by hand on 2026-12-25, after everything above: names certain wherever they stand (glued to the word before them, an
# apostrophe one letter off: "Raf'i", "to'Umar"), and words whose neighbour tells which one is meant (in the Ḥaram, it is Ḥarām).
# A ' below stands for any apostrophe. The new text has the letters of the old one, so `check` holds.
def rule(line):
    """A line of the table: the letters one of which a text must hold, the pattern, the new text."""
    old, new = line.split(' > ')
    bare = re.sub(r"\(\?[^()]*\)", '', re.sub(r"\\[()]", '', old))
    holds = [max(re.findall('[A-Za-z]+', re.sub(r"\\.|\[[^]]*\]", ' ', one)), key=len) for one in bare.split('|')]
    return holds, re.compile(old.replace("'", "['’‘]")), new
LAST = [rule(line) for line in r"""
Khudri\b > Khudrī
\bTirmidhi\b > Tirmidhī
(?<=Yasār Al-)Muzani\b|(?<=Islam al-)Muzani\b > Muzanī
(?<=ʿAmr Al-)Badri\b|(?<=Masʿūd Al-)Badri\b > Badrī
\bNajrani\b > Najrānī
\bAnsars\b > Anṣārs
\bansar\b > anṣār
(?<=[a-z])'Umar\b|(?<=Ibn )'Umar\b > ʿUmar
(?<=[a-z])'Abdullah\b > ʿAbdullāh
(?<=[a-z])'Aishah\b > ʿĀʾishah
'?Ai'sha\b > ʿĀʾisha
(?<=[Ii]bn )'?abbas\b|(?<=bin )'?abbas\b > ʿabbās
(?<=O')Abbas\b > ʿAbbās
\bRaf'i\b > Rāfiʿ
\bNaf'i\b > Nāfiʿ
\bMua'dh\b > Muʿādh
\bMua'wiya\b > Muʿāwiya
\bIsm'ail\b > Ismāʿīl
\bRab'iah\b > Rabīʿah
\bRab'i\b > Rabīʿ
\bAsha'ri\b > Ashʿarī
\bSh'uaib\b|\bShua'ib\b > Shuʿaib
\bSh'ubah\b > Shuʿbah
\bMa'sud\b|\bMasu'd\b > Masʿūd
\bA'sim\b > ʿĀṣim
\bA'bdullah\b > ʿAbdullāh
\bKhadi'j\b > Khadīj
\bJaf'ar\b > Jaʿfar
\bJush'um\b > Juʿshum
\bSai'da\b > Sāʿida
\bSai'b\b > Sāʾib
\bSai'd\b > Saʿīd
\bAsm'a\b > Asmāʾ
\bTa'nim\b > Tanʿīm
\bK'ab\b > Kaʿb
\bsa'd(?= said) > saʿd
\bAt'a\b > ʿAṭāʾ
(?<=As-)S'ab\b|(?<=As-)Sab(?= bin) > Ṣaʿb
\bWa'ala\b > Waʿala
\bSha'm\b > Shām
\bDa'wud\b > Dāwūd
\bSu'rah\b > Sūrah
(?<=Abū Ash-)shatha\b > shaʿthāʾ
(?<=Abī Ash-)Shatha\b > Shaʿthāʾ
\bBaida' > Baidāʾ
(?<=[Aa]l-)Muta'awwalin\b > Mutaʾawwalīn
\bMuadh'dhin\b > Muʾadhdhin
\bmuadhdhins\b > muʾadhdhins
\b(ra'kahs|raka'hs)\b > rakʿahs
\bRa'kat\b > Rakʿat
\bsa's\b > ṣāʿs
\bRuk'u\b > Rukūʿ
\bruk'u\b > rukūʿ
\bmi'rad\b > miʿrāḍ
\bMir'ad\b > Miʿrāḍ
\bSai\b(?!') > Saʿī
(?<=[Tt]he )wala'|(?<=[Hh]is )wala'|(?<=their )wala'|(?<=mother's )wala' > walāʾ
(?<=al-)Wala'|(?<=His )Wala'|(?<=his )Wala\b|(?<=slave’s )Wala\b > Walāʾ
\b(?<=[Tt]he )Haram\b > Ḥaram
(?<=[Mm]asjid [Aa]l-)Haram\b|(?<=Masjid-ul-)Haram\b|(?<=Masjid-ul )Haram\b|(?<=Masjid-Al-)Haram\b|(?<=Mashʿar al-)Haram\b|(?<=made )Haram\b|(?<=are )Haram\b|(?<=arte )Haram\b|(?<=[Ii]s )Haram\b > Ḥarām
\bmashar(?= al-ḥarām) > mashʿar
(?<=by Al-)Hakim\b|(?<=and [Aa]l-)Hakim\b|(?<=that )Hakim(?= in his Mustadrak)|(?<=Al-)Hakim(?= transmitted) > Ḥākim
(?<=Narrated )Hakim(?= bin)|(?<=bin )Hakim(?= \(one)|(?<=Hishām b. )Hakim\b > Ḥakīm
\b(?<=al-)Qada'(?= in Dh) > Qaḍāʾ
(?<=[Dd]hul-)Qada\b|(?<=Dhu'l-)Qada\b > Qaʿda
(?<=Ḥāritha to )Muta\b > Muʾta
(?<=marriage \()Muta' > Mutʿa
(?<=-)Anam\b|(?<=al- )Anam\b > Anʿām
(?<=al-)Maida\b > Māʾida
(?<=son of )Adam\b|(?<=come to )Adam\b > Ādam
(?<=[Ss]on of )adam\b > ādam
(?<=word )Saba'a\b > Ṣabaʾa
\bfitr\b > fiṭr
\bkhalifa\b > khalīfa
\bsultan\b > sulṭān
\bwali\b(?=\)| \(friend) > walī
\bhanif\b > ḥanīf
\bkharaj\b > kharāj
\babdal\b > abdāl
(?<=a )Shahid\b|(?<=\[)Shahid\b > Shāhid
\bJadhah\b > Jadhʿah
\bQaif\b > Qāʾif
\bsadaqat\b > ṣadaqāt
\bSadaqat\b > Ṣadaqāt
\brajiun\b > rājiʿūn
\bjam'iah\b > jāmiʿah
\brak'atu\b > rakaʿtu
(?<=Amma )Badu\b > Baʿdu
(?<=Amma )b'adu\b > baʿdu
\bJalalahu\b > Jalālahu
(?<=[ (\n])'alaihi\b > ʿalaihi
(?<=[a-z])'alaihi\b > ʿalaihi
\balayhis\b > ʿalayhis
\b([Ww])a 'ala\b > \1a ʿalā
\b([Ww])a ala(?= ibad) > \1a ʿalā
(?<=laita )'ala\b|(?<=Ḥayya )'ala\b > ʿalā
\bshayin\b > shayʾin
\billAllah\b > illAllāh
(?<=Subḥān-)Allahil\b > Allāhil
\bYarhamukAllah\b > YarḥamukAllāh
\bYarhamuka'llah\b > Yarḥamuka'llāh
\brahmatAllahi\b > raḥmatAllāhi
\brahmatulah\b > raḥmatulāh
\bWarahmat-ullāh > Waraḥmat-ullāh
\brahmatu'llahi\b > raḥmatu'llāhi
""".strip().splitlines()]
def last(text):
    for holds, old, new in LAST:
        if any(one in text for one in holds): text = old.sub(new, text)
    return ARTICLE.sub(article, text)
OPENS = re.compile(r"(?::|\b(?:said|saying|says|replied|asked|added)[^.:“”\"]{0,30},)\s*$")
def check(before, after):
    """Marks only: the same letters in the same case, the same words, nothing else touched."""
    strip = lambda x: re.sub(f"[{Q}]", '', plain(x))
    assert strip(before) == strip(after), (before, after)
    assert len(before.split()) == len(after.split()), (before, after)

# ---------------------------------------------------------------- the packs

DEFAULT = json.loads(USUAL.read_text()) if USUAL.exists() else {}
SPELLED = {word for word in [*DEFAULT.values(), *FIXED.values(), *SHORT.values(), 'saʿīd'] if MARK.search(word)}


def both(arabic, narrator, text, log=None):
    """A hadith's narrator line and text with their marks."""
    table, out = index(arabic), []
    for old in (narrator, text):
        new = marked(arabic, old, log, None, table) if old else old
        check(old, new)
        out.append(new)
    return out


# Backticks the source put in a heading where a sign or an apostrophe belongs.
HEADING_SIGNS = {'An-Na`am': 'An-Naʿam', 'People`s': "People's", 'Sa`y': 'Saʿy', '(`Id)': '(ʿĪd)'}


def heading(fields):
    """The six texts of a chapter heading (Arabic, English, opening Arabic, opening English, closing Arabic, closing
    English), the English with its marks."""
    out = list(fields)
    for own in (0, 2, 4):
        old = out[own + 1]
        if old:
            arabic = ' '.join(fields[at] for at in (own, 0, 2, 4) if fields[at])
            out[own + 1] = marked(arabic, old)
            check(old, out[own + 1])
            for wrong, right in HEADING_SIGNS.items():
                out[own + 1] = out[own + 1].replace(wrong, right)
    return out


def _part(job):
    arabics, log = job, {}
    return [both(*row, log) for row in arabics], log


def book(rows, workers=4):
    """`both` for a whole book, [(arabic, narrator, text)], on a few cores: ([[narrator, text]], what changed)."""
    parts = [rows[at:at + 400] for at in range(0, len(rows), 400)]
    log, out = collections.Counter(), []
    if len(parts) < 3:
        done = map(_part, parts)
    else:
        pool = multiprocessing.get_context('fork').Pool(workers)
        done = pool.imap(_part, parts)
    for texts, changed in done:
        out += texts
        log.update(changed)
    if len(parts) >= 3:
        pool.close()
        pool.join()
    return out, log


def packs(only=None):
    sys.path.insert(0, str(HERE))
    import reblock_packs as PACKS
    for path in sorted((HERE.parent / 'Resources/Data/Hadith').glob('*.hpk')):
        if only and path.stem != only:
            continue
        pack = PACKS.Hpk(path.read_bytes())
        yield path.stem, [row[1] for row in pack.rows], [tuple(bytes(field).decode('utf-8') for field in texts[:3]) for texts in pack.text_rows()]


def _count(rows):
    counts = {}
    for arabic, *texts in rows:
        if not any(texts):
            continue
        table = index(arabic)
        for text in texts:
            for m in tokens(text):
                for _, p, article in pieces(split(m.group())[1], table):
                    low = norm(p).strip("'")
                    if len(low) < 2:
                        continue
                    capital = p.strip(Q)[0].isupper() or article
                    if (english(low) or english(low.replace("'", ''))) and low not in (NAMES if capital else LOWER):
                        continue
                    found = match(p.strip(Q), table)
                    tie = len(found) > 1 and found[1][0] - found[0][0] < 0.15
                    counts.setdefault(low, collections.Counter())['~' if tie else found[0][1] if found else '-'] += 1
    return counts


def learn():
    """The usual spelling of every word at least three hadiths agree on, 85 in 100 of them."""
    jobs = [rows[at:at + 400] for _, _, rows in packs() for at in range(0, len(rows), 400)]
    total, usual, english_like = {}, {}, []
    with multiprocessing.get_context('fork').Pool(4) as pool:
        for counts in pool.imap_unordered(_count, jobs):
            for word, found in counts.items():
                total.setdefault(word, collections.Counter()).update(found)
    for word, found in sorted(total.items()):
        spelled = [(o, n) for o, n in found.most_common() if o not in '~-']
        if not spelled or word in FIXED or word in PLAIN:
            continue
        fits, seen = sum(n for _, n in spelled), sum(found.values())
        if seen >= 10 and fits / seen < .15:
            english_like.append(word)                 # "favour": an English word an Arabic one happens to fit
        elif fits >= 3 and spelled[0][1] / fits >= .85 and fits / seen >= .3:
            usual[word] = spelled[0][0]
    usual.update({word: word for word in english_like})
    USUAL.write_text(json.dumps(usual, ensure_ascii=False, indent=0, sort_keys=True) + '\n')
    print(len(usual), 'usual spellings')


def report():
    total = collections.Counter()
    for slug, _, rows in packs():
        _, log = book(rows)
        total.update(log)
        print(f'{slug}: {sum(log.values())} words to mark')
    print('; '.join(f'{a} > {b} ({n})' for (a, b), n in total.most_common(60)) or 'nothing left to mark')


if __name__ == '__main__':
    if '--learn' in sys.argv:
        learn()
    elif '--show' in sys.argv:
        slug, number = sys.argv[-2:]
        for _, ids, rows in packs(slug):
            for row in (r for i, r in zip(ids, rows) if i == int(number)):
                print(*row[1:], sep='\n')
                print(*both(*row), sep='\n')
    else:
        report()
