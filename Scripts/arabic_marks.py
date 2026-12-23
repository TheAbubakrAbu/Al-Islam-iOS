#!/usr/bin/env python3
"""The marks of the Arabic the app shows: every vowel, shaddah and tanween, no sukoon added.

Titles, labels and names take theirs from the hand-checked lists in arabic_marks.json; duas keep the marks their
source has and gain the ones it lacks. Only marks are ever added: the letters stay as they were (the few source
misspellings that are corrected are listed under "fixes" and in the lists themselves).
Never used on the Quran's text, a hadith's text, a published translation, or a word that search matches bare.
See Docs/Product/Transliteration Design.md. Used by transliteration_packs.py.
"""
import json
import pathlib
import re
import unicodedata

DATA = json.loads((pathlib.Path(__file__).resolve().parent / 'arabic_marks.json').read_text())
FATHA, DAMMA, KASRA, SHADDA, SUKUN, TANWEEN = '\u064E', '\u064F', '\u0650', '\u0651', '\u0652', '\u064B'
MARK = '\u064B-\u0657\u0670\u06D6-\u06ED\u08F0-\u08F2'
LETTERS = '\u0621-\u063A\u0640-\u065F\u0670-\u06D3\u06D6-\u06ED\u06FA-\u06FF'
WORD = re.compile(f'[{LETTERS}]+')
TOKEN = re.compile(f'[{LETTERS}]+|[^{LETTERS}]+')
RUN = re.compile(f'[{LETTERS}]+(?: [{LETTERS}]+)*')
SUN = set('تثدذرزسشصضطظلن')
VOWEL = set('\u064B\u064C\u064D\u064E\u064F\u0650\u0656\u0657\u08F0\u08F1\u08F2\u0670')
STILL = set('\u0652\u06E1')
ALIF = 'اٱ'


def bare(text):
    return re.sub('[\u064B-\u0652\u0670]', '', unicodedata.normalize('NFC', text))


def parse(word):
    """[[letter, its marks]…]"""
    out = []
    for character in unicodedata.normalize('NFC', word.replace('\u0640', '')):
        if re.match(f'[{MARK}]', character):
            if out:
                out[-1][1].add(character)
        else:
            out.append([character, set()])
    return out


def skeleton(word):
    return re.sub('[أإآٱ]', 'ا', ''.join(letter for letter, _ in parse(word)))


def incomplete(w):
    if '\u0640' in w and len(w)<4: return ''
    L=parse(w); n=len(L)
    if n<2: return ''
    v=lambda i: bool(L[i][1]&VOWEL); s=lambda i: bool(L[i][1]&STILL); c=lambda i:L[i][0]
    i=0
    # joined prefixes with their vowel
    while i<n-2 and c(i) in 'وفبكل' and v(i): 
        if c(i+1) in 'اٱ' and i+2<n and c(i+2)=='ل': i+=1; break
        if c(i)=='ل' and c(i+1)=='ل' and i+2<n: i+=2; break
        break
    if c(i) in 'اٱ' and i+1<n and c(i+1)=='ل' and not v(i+1) and n-i>3:
        j=i+2
        if c(j) in SUN:
            if SHADDA not in L[j][1]: return 'sun letter without shadda'
        if c(j) not in 'اٱآ' and not v(j) and not (j==n-1): return 'letter after the article has no vowel'
        i=j
    elif c(i)=='ل' and i>0 and c(i-1)=='ل':
        pass
    if c(i) not in 'اٱآ' and not v(i) and not s(i): return 'first letter has no vowel'
    for k in range(max(i,1),n):
        p=k-1
        if c(k) in 'اى' and not v(k) and not (L[k][1]&{'\u0654','\u0655'}):
            if c(k)=='ا' and k==n-1 and c(p)=='و': continue
            if c(p) in 'اٱآلأإ' and p<i: continue
            if not (L[p][1]&{FATHA,'\u064B','\u08F0','\u0670'}) and c(p) not in 'اٱآ' and p>=i: return f'no fatha before {c(k)}'
        if c(k)=='ة' and c(p) not in 'اآ' and FATHA not in L[p][1] and p>=i: return 'no fatha before ة'
        if k<n-1 and p>=i and not v(k) and not v(p) and not s(k) and not s(p) and c(k) not in 'اٱآى' and c(p) not in 'اٱآىوي': return f'two bare letters {c(p)}{c(k)}'
        if k<n-1 and p>=i and c(p) in 'وي' and not v(p) and not v(k) and c(k) not in 'اٱآىوي' and not (p-1>=0 and v(p-1)): return f'two bare letters {c(p)}{c(k)}'
    return ''


def complete(w):
    """Adds the marks spelling alone settles (the fatha before an alif, the shaddah of a sun letter); returns the word"""
    if '\u0640' in w: w=w.replace('\u0640','')
    L=parse(w); n=len(L)
    if n<2 or not any(x[1]&(VOWEL-{'\u0670'}) for x in L): return w
    if L[0][0]=='ب' and n>4 and L[1][0]=='ا' and L[2][0]=='ل' and not L[0][1]: L[0][1].add(KASRA)
    has=lambda i: bool(L[i][1]&(VOWEL|STILL)); c=lambda i:L[i][0]
    def add(i,m): L[i][1].add(m)
    # lam-alif typed with its fatha on the alif
    for i in range(1,n):
        if c(i)=='ا' and FATHA in L[i][1]:
            L[i][1].discard(FATHA); add(i-1,FATHA) if not has(i-1) else None
        if c(i)=='ا' and SHADDA in L[i][1]: L[i][1].discard(SHADDA); add(i-1,SHADDA)
        if c(i)=='ا' and '\u064B' in L[i][1] and not has(i-1): L[i][1].discard('\u064B'); add(i-1,'\u064B')
    i=0
    if c(0) in 'وف' and not has(0) and n>2 and (c(1) in 'اٱأإآ' or has(1)): add(0,FATHA)
    if c(0) in 'وفبكل' and has(0) and n>3: i=1
    if c(i) in 'اٱ' and i+2<n and c(i+1)=='ل' and not (L[i+1][1]&(VOWEL)):
        j=i+2
        if c(j) in SUN and SHADDA not in L[j][1] and has(j) and ''.join(x[0] for x in L[i:]) not in ('الله',): add(j,SHADDA)
        if c(j)=='ل' and j+1<n and c(j+1)=='ه' and ''.join(x[0] for x in L[j:j+2])=='له' and n-j in (2,3,4) and (n==j+2 or c(j+2)=='م'):
            add(j,SHADDA); 
            if not has(j): add(j,FATHA)
        i=j
    elif c(0)=='ل' and n>=3 and ''.join(x[0] for x in L)=='لله':
        add(1,SHADDA); add(1,FATHA) if not has(1) else None
        if not has(0): add(0,KASRA)
    for k in range(max(i,0)+1,n):
        p=k-1
        if has(p) or c(p) in 'اٱآى': continue
        if L[p][1]-{SHADDA}: continue
        if c(k) in 'اى' and not has(k) and not (c(k)=='ا' and k==n-1 and c(p)=='و'): add(p,FATHA)
        elif c(k)=='ة': add(p,FATHA)
        elif c(k)=='و' and not has(k) and SHADDA not in L[k][1] and c(p) not in 'وي' and any(x[1]&VOWEL for x in L) and not (k+1<n and c(k+1) in 'اٰ'): add(p,DAMMA)
        elif c(k)=='ي' and not has(k) and SHADDA not in L[k][1] and c(p) not in 'وي' and any(x[1]&VOWEL for x in L) and not (k+1<n and c(k+1) in 'اءأ'): add(p,KASRA)
    return ''.join(ch+''.join(sorted(m,key=lambda x:(x!=SHADDA,x))) for ch,m in L)


FIXES = {str([(c, sorted(m)) for c, m in parse(old)]): new for old, new in DATA['fixes'].items()}
WORDS = {skeleton(word): word for word in DATA['words'].split()}


def merge(word, model, over=False):
    """The word's own marks, and the model's where the word has none (or, `over`, where they disagree)."""
    mine, theirs, out = parse(word), parse(model), ''
    for at in range(1, len(mine)):
        if mine[at][0] == 'ا' and TANWEEN in mine[at][1]:
            mine[at][1].discard(TANWEEN)
            if not mine[at - 1][1] & VOWEL:
                mine[at - 1][1].add(TANWEEN)
    assert len(mine) == len(theirs), (word, model)
    for (_, own), (letter, model_marks) in zip(mine, theirs):
        settled = VOWEL | STILL
        vowel = own & settled
        if not vowel or (over and model_marks & VOWEL):
            vowel = model_marks & settled
        double = {SHADDA} if SHADDA in model_marks else set()
        out += letter + ''.join(double) + ''.join(sorted(vowel | (own - settled - {SHADDA})))
    return out


def dua_tokens(number, text):
    tokens = TOKEN.findall(text)
    new = [FIXES.get(str([(c, sorted(m)) for c, m in parse(token)]), token) for token in tokens]
    at = [i for i, token in enumerate(new) if WORD.fullmatch(token)]
    done = set()
    for owner, line in DATA['duas']:
        if owner not in ('*', number):
            continue
        model = line.split()
        want = [skeleton(word) for word in model]
        for start in range(len(at) - len(model) + 1):
            places = at[start:start + len(model)]
            if any(i in done for i in places) or [skeleton(new[i]) for i in places] != want:
                continue
            for i, word in zip(places, model):
                new[i] = merge(new[i], word, over=True)
                done.add(i)
    for i in at:
        if i not in done:
            word = complete(new[i])
            if incomplete(word) and skeleton(word) in WORDS:
                word = merge(word, WORDS[skeleton(word)])
            new[i] = word
    return tokens, new


def dua(number, text, excerpt=None):
    """A dua with the marks it lacks; `excerpt` is the shorter line the entry also holds, cut from the same text."""
    tokens, new = dua_tokens(number, text)
    if excerpt is None:
        return ''.join(new)
    starts, place = [], 0
    for token in tokens:
        starts.append(place)
        place += len(token)
    out, after = [], 0
    for piece in excerpt.split(' … '):
        begin = text.index(piece, after)
        after = begin + len(piece)
        edge = any(WORD.fullmatch(token) and (start < begin < start + len(token) or start < after < start + len(token))
                   for start, token in zip(starts, tokens))
        if edge:    # cut inside a word ("I do ask" without its "do")
            out.append(''.join(dua_tokens(number, piece)[1]))
            continue
        said = ''
        for start, token, word in zip(starts, tokens, new):
            if start >= after or start + len(token) <= begin:
                continue
            whole = start >= begin and start + len(token) <= after
            said += word if whole else token[max(0, begin - start):after - start]
        out.append(said)
    return ' … '.join(out)


def title(text):
    """A whole title or label from the list, its closing mark kept."""
    core = text.strip(' ؟?')
    known = DATA['titles'].get(bare(core))
    return text.replace(core, known) if known else text


def titles_in(text):
    """The listed titles inside other text ("Companions of the Cave (أصحاب الكهف)")."""
    def one(match):
        words, out = match.group(0).split(' '), []
        while words:
            for size in range(len(words), 0, -1):
                known = DATA['titles'].get(bare(' '.join(words[:size])))
                if known and unlisted(' '.join(words[:size])):
                    out.append(known)
                    words = words[size:]
                    break
            else:
                out.append(words.pop(0))
        return ' '.join(out)
    return RUN.sub(one, text)


def unlisted(text):
    """The words of a label that still lack a mark."""
    return [word for word in WORD.findall(text) if incomplete(word)]


# ------------------------------------------------------------------------------ the compilers' chapter headings

NOT_BEFORE, NOT_AFTER = r'(?<![\u0621-\u0652\u0670])', r'(?![\u0621-\u0652\u0670])'
HONORIFICS = [(re.compile(NOT_BEFORE + bare_words + NOT_AFTER), voweled) for bare_words, voweled in (
    ('صلى الله عليه وسلم', 'صَلَّى اللَّهُ عَلَيهِ وَسَلَّمَ'), ('صلى الله تعالى عليه وسلم', 'صَلَّى اللَّهُ تَعَالَى عَلَيهِ وَسَلَّمَ'),
    ('رض[ىي] الله تعالى عنهما', 'رَضِيَ اللَّهُ تَعَالَى عَنهُمَا'), ('رض[ىي] الله عنهما', 'رَضِيَ اللَّهُ عَنهُمَا'),
    ('رض[ىي] الله تعالى عنهم', 'رَضِيَ اللَّهُ تَعَالَى عَنهُم'), ('رض[ىي] الله عنهم', 'رَضِيَ اللَّهُ عَنهُم'),
    ('رض[ىي] الله تعالى عنها', 'رَضِيَ اللَّهُ تَعَالَى عَنهَا'), ('رض[ىي] الله عنها', 'رَضِيَ اللَّهُ عَنهَا'),
    ('رض[ىي] الله تعالى عنه', 'رَضِيَ اللَّهُ تَعَالَى عَنهُ'), ('رض[ىي] الله عنه', 'رَضِيَ اللَّهُ عَنهُ'),
    ('عليهما السلام', 'عَلَيهِمَا السَّلَام'), ('عليهم السلام', 'عَلَيهِمُ السَّلَام'),
    ('عليها السلام', 'عَلَيهَا السَّلَام'), ('عليه السلام', 'عَلَيهِ السَّلَام'), ('سورة(?= )', 'سُورَةُ'))]
# Words the headings leave bare that read one way in every heading that does.
SMALL = {'في': 'فِي', 'فى': 'فِي', 'لا': 'لَا', 'ما': 'مَا', 'ولا': 'وَلَا', 'جاء': 'جَاءَ', 'من': 'مِنَ', 'وهو': 'وَهُوَ',
         'اللهِ': 'اللَّهِ', 'السّلامَ': 'السَّلَامَ', 'السّلامُ': 'السَّلَامُ'}
SMALL_WORD = re.compile(NOT_BEFORE + '(' + '|'.join(sorted(SMALL, key=len, reverse=True)) + ')' + NOT_AFTER)
PARTS = [(re.compile(NOT_BEFORE + re.escape(old) + NOT_AFTER), new) for old, new in DATA['headingParts'].items()]
SECTION = {'الفصل الأول': 'الفَصلُ الأَوَّل', 'الفصل الثاني': 'الفَصلُ الثَّانِي', 'الفصل الثالث': 'الفَصلُ الثَّالِث'}


def chapter(first):
    """"baabu" before a title in the genitive or a sentence, "baabun" before one that opens in the nominative."""
    letters = parse(first)
    opens = letters and letters[-1][1] & {DAMMA, '\u064C'} and letters[0][0] != 'و'
    return 'بَابٌ' if opens else 'بَابُ'


def heading(text):
    """A compiler's chapter heading: the hand list where its words were bare, else "Chapter" and the honorifics."""
    known = DATA['headings'].get(text.strip())
    if known:
        return known
    parted = re.fullmatch(r'\s*(.*?)(\s*-\s*)(الفصل \S+)\s*', text)
    if parted and parted[1] in DATA['headings'] and parted[3] in SECTION:
        return DATA['headings'][parted[1]] + parted[2] + SECTION[parted[3]]
    for pattern, voweled in HONORIFICS + PARTS:
        text = pattern.sub(lambda _, voweled=voweled: voweled, text)
    opening = re.match(r'(-?)باب( *[:.]? *)(\S+)', text)
    if opening:
        word = 'بَابٌ' if opening[2].strip() else chapter(opening[3])
        text = opening[1] + word + text[opening.start(2):]
    return SMALL_WORD.sub(lambda match: SMALL[match[1]], text)
