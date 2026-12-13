"""The title of a narrator's page: his name in full, and no two pages under one title.

Abu, 2026-12-13: "A lot of narrators dont have full names make sure no overlap." Until then a page was
titled by the fullest written form met in a fifth of his mentions, so the men the books name most were
titled by the one word the books use for them ("Shu'bah", "Malik", "Qatadah", "al-A'mash": 314 people,
71,000 narrations), and 1,608 titles stood on two pages or more.

`titles(pages, transliterate)` takes {id: page} where a page is
    key        the engine's key for him (his sunnah.com name folded, articles off), or the name as written
    canonical  the engine's name for him (sunnah.com's, unvocalized)
    person     True where the engine says who he is (sunnah.com's tags, or its rules from them)
    mentions   how many narrations name him
    forms      {folded written form: Counter(the form as the books vocalize it)}
    own        a form that titles him whatever its share (import_engine_chains.OWN_NAME), or None
and returns {id: (form, text, why)}: the form chosen, the text that titles the page, the rule that chose it.

A person's title (`full_form`) is a form the books themselves write of him, never one put together: of
his written forms that lie within sunnah.com's name for him and hold the name he is commonly written
by, the one that holds the most of that name (a closing nisba aside) and of every other form he is
commonly written by ("Ibn Shihab az-Zuhri", "Sulaiman ibn Mihran al-A'mash"), in the fewest words. A
man known by a name sunnah.com's does not hold keeps it ("Abu Mu'awiyah"). A title still one word takes
the fullest form written of him three times ("A'ishah Umm al-Mu'minin", "Ma'mar ibn Rashid").

Then no two pages under one title, as far as the books allow. A name as written keeps its title: it is
all that page is, the mentions the engine cannot say whose they are. A person who meets one, and every
person but the most narrated where people meet, takes a fuller form of his own: one within sunnah.com's
name, else one the books write three times ("Muhammad ibn Ja'far Ghundar"), else sunnah.com's nisba for
him set after his title, vocalized as the books vocalize that nisba (`lexicon_of`; the one title that
is put together, and only from his own name). Two pages stay under one title where nothing of his name
is left to add: two people sunnah.com names alike, or a person titled by his whole name beside the same
name unread.
"""
from collections import Counter, defaultdict

FIFTH = 5               # a form is "commonly written" from a fifth of his mentions
WRITTEN = 3             # a one-word title takes a fuller form the books write this often
LEXICON_SHARE, LEXICON_MIN = 0.95, 2
# A written form that explains a name instead of giving it: "محمد يعني ابن جعفر", "يحيى وهو ابن سعيد".
GLOSS = {'يعني', 'وهو', 'هو', 'وهي', 'هي', 'او', 'اظنه', 'احسبه', 'اراه', 'ابني', 'ابنا'}
CASE_ENDINGS = '\u064b\u064c\u064d\u064e\u064f\u0650'
MARKS = '\u064b\u064c\u064d\u064e\u064f\u0650\u0651\u0652'
SECOND_MIN, SECOND_SHARE = 3, 0.002   # word_lexicon: when a second reading is another name


def words(form):
    """A form's words as names: "ابن" and "بن" are one word, and a kunyah is one name in every case."""
    return ['بن' if w == 'ابن' else 'ابو' if w in ('ابي', 'ابا') else w for w in form.split()]


def within(small, big):
    """Whether `small`'s words all stand in `big`, in order."""
    rest = iter(big)
    return all(any(a == b for b in rest) for a in small)


def plain(form):
    return not GLOSS & set(form.split())


def own_forms(page):
    """His written forms, "أبي بريدة" counted as "بريدة": where "أبي" before a man's own first name is "my
    father" (Abdullah ibn Buraydah's "عن أبي بريدة") and no kunyah of his, it is no part of his name."""
    canon = words(page['key'])
    forms = {}
    for form, texts in page['forms'].items():
        w = form.split()
        if page['person'] and len(w) > 1 and w[0] in ('ابو', 'ابي', 'ابا') and canon[0] != 'ابو' \
                and w[1] == canon[0] and within(words(' '.join(w[1:])), canon):
            form = ' '.join(w[1:])
            texts = Counter({' '.join(t.split()[1:]): n for t, n in texts.items()})
        forms.setdefault(form, Counter()).update(texts)
    return forms


def text_of(page, form):
    return page['forms'][form].most_common(1)[0][0]


def common_form(page):
    """The title until 2026-12-13: the fullest written form met in a fifth of his mentions."""
    forms = page['forms']
    total = sum(sum(c.values()) for c in forms.values())
    candidates = [(f, c) for f, c in forms.items() if sum(c.values()) * FIFTH >= total or f == page.get('own')] \
        or list(forms.items())
    return max(candidates, key=lambda fc: (len(fc[0].split()), sum(fc[1].values()), fc[0]))[0]


def full_form(page):
    """His name in full, of the forms the books write: (form, why)."""
    short = common_form(page)
    if not page['person']:
        return short, 'as written'
    if page.get('own'):
        return short, 'own'
    counts = {f: sum(c.values()) for f, c in page['forms'].items()}
    total = sum(counts.values())
    canon, raw = words(page['key']), page['canonical'].split()
    chosen, why = short, 'kept'
    if within(words(short), canon):
        # Every word of sunnah.com's name but a closing nisba, and every word of a form the books commonly
        # write ("الزهري" beside "ابن شهاب"): the written form of his that holds the most of them, in the
        # fewest words.
        core = canon
        if len(canon) >= 3 and raw[-1].startswith('ال') and \
                ('بن' in canon[:-1] or 'بنت' in canon[:-1] or canon[0] in ('ابو', 'ام')):
            core = canon[:-1]
        common = [words(f) for f, n in counts.items() if n * FIFTH >= total and within(words(f), canon)]
        wanted = Counter(core)
        for c in common:
            wanted |= Counter(c)
        best = None
        for f, n in counts.items():
            w = words(f)
            if not within(w, canon) or not within(words(short), w):
                continue
            covered = sum((Counter(w) & wanted).values())
            score = (sum(1 for c in common if within(c, w)), covered, covered - len(w), n, f)
            if best is None or score > best[0]:
                best = (score, f)
        if best[1] != short:
            chosen, why = best[1], 'full'
    if len(chosen.split()) == 1:
        # One name still ("عائشة", "معمر"): the fullest form the books write of him three times.
        more = [(len(f.split()), n, f) for f, n in counts.items()
                if n >= WRITTEN and 1 < len(f.split()) <= 5 and words(f)[:1] == words(chosen) and plain(f)]
        if more:
            chosen, why = max(more)[2], 'written'
    return chosen, why


def fuller(page, form, taken, title_of):
    """A form of his fuller than `form` whose title no other page holds: (form, why) or None."""
    counts = {f: sum(c.values()) for f, c in page['forms'].items()}
    canon, now = words(page['key']), words(form)
    known = within(now, canon)
    options = []
    for f, n in counts.items():
        w = words(f)
        if len(w) <= len(now) or len(w) > 7 or not within(now, w):
            continue
        if within(w, canon):
            options.append((1, n, -len(w), f))          # his own name, by sunnah.com
        elif n >= (2 if not known else WRITTEN) and plain(f):
            options.append((0, n, -len(w), f))          # a name the books add to it ("غندر"), written often
    for _, _, _, f in sorted(options, reverse=True):
        if title_of(text_of(page, f)) not in taken:
            return f
    return None


def is_nisba(word):
    """Whether a written word is a nisba: the article, and a closing ya ("الطَّنَافِسِيُّ")."""
    bare = ''.join(ch for ch in word if 'ء' <= ch <= 'ي' or ch == 'ٱ')
    return bare.startswith(('ال', 'ٱل')) and bare.endswith('ي') and len(bare) > 4


def lexicon_of(pages, transliterate):
    """{folded nisba: its text, the case ending off} where the books vocalize it one way."""
    seen = defaultdict(Counter)
    texts = defaultdict(Counter)
    for page in pages.values():
        for form, c in page['forms'].items():
            for text, n in c.items():
                parts, ws = text.split(), form.split()
                if len(parts) != len(ws):
                    continue
                for part, w in zip(parts, ws):
                    if is_nisba(part):
                        part = part.rstrip(CASE_ENDINGS)
                        seen[w][transliterate(part)] += n
                        texts[(w, transliterate(part))][part] += n
    lexicon = {}
    for w, c in seen.items():
        reading, n = c.most_common(1)[0]
        if n >= LEXICON_MIN and n >= LEXICON_SHARE * sum(c.values()) and reading:
            lexicon[w] = texts[(w, reading)].most_common(1)[0][0]
    return lexicon


# Sunnah.com's name for a person opens with one of these when it describes him and does not name
# him ("امرأة هنيدة بن خالد", "والد أبي إبراهيم الأشهلي"): no English is composed from it.
DESCRIBED = {'امراه', 'ابنه', 'ابن', 'بنت', 'جد', 'جده', 'والد', 'والده', 'عم', 'عمه', 'خال', 'خاله', 'اخ', 'اخت',
             'مولي', 'مولاه', 'زوج', 'زوجه', 'رجل', 'شيخ', 'صاحب'}


def word_lexicon(pages, transliterate, fold):
    """{folded word: its text, the case ending off} for every word of a name the books vocalize one
    way (`LEXICON_SHARE` of at least `LEXICON_MIN` times). Folded as written, its article kept:
    "الحسن" does not read "حسن"."""
    seen = defaultdict(Counter)
    texts = defaultdict(Counter)
    for page in pages.values():
        for c in page['forms'].values():
            for text, n in c.items():
                for part in text.split():
                    w = fold(part)
                    if w and any(mark in part for mark in MARKS):
                        part = part.rstrip(CASE_ENDINGS)
                        seen[w][transliterate(part)] += n
                        texts[(w, transliterate(part))][part] += n
    lexicon = {}
    for w, c in seen.items():
        reading, n = c.most_common(1)[0]
        total = sum(c.values())
        # Another reading met three times and in one mention of five hundred, and not the first with
        # a vowel left off ("Thabt" for "Thabit"), is another name the same letters spell ("سَلِمَة"
        # beside "سَلَمَة", "عُلَيّ" beside "عَلِيّ"): the word is left unread.
        other = any(m >= SECOND_MIN and m >= SECOND_SHARE * total and not slip(r, reading)
                    for r, m in c.items() if r != reading)
        if n >= LEXICON_MIN and n >= LEXICON_SHARE * total and reading and not other:
            lexicon[w] = texts[(w, reading)].most_common(1)[0][0]
    return lexicon


def slip(reading, full):
    """`reading` is `full` with marks left off: its letters in order, an unvowelled ي or و read as the
    vowel it carries in the other."""
    plain = lambda t: t.lower().replace('y', 'i').replace('w', 'u')
    rest = iter(plain(full))
    return all(ch in rest for ch in plain(reading))


def from_canonical(unwritten, pages, transliterate, fold, taken):
    """{id: English} for the people the books never write by name ("عن أبيه" every time: Aslam
    al-Adawi is met 45 times and named in none), read from sunnah.com's name for them with the
    vowels the shelf gives each of its words. None where a word of the name is not vocalized one
    way on the shelf, where the name describes him, and where the English is another page's title.
    `unwritten`: [(id, sunnah.com's name)], the most narrated first."""
    lexicon = word_lexicon(pages, transliterate, fold)
    out = {}
    taken = set(taken)
    for k, canonical in unwritten:
        keys = [fold(w) for w in canonical.split()]
        # "بن أبي هلال": the kunyah inside a name, which the lexicon leaves unread because the same
        # letters are Ubayy where they stand alone.
        texts = ['\u0623\u064e\u0628\u0650\u064a' if w == 'ابي' and 0 < i < len(keys) - 1 and keys[i + 1] != 'بن'
                 else lexicon.get(w) for i, w in enumerate(keys)]
        if not keys or not all(keys) or keys[0] in DESCRIBED or not all(texts):
            continue
        english = transliterate(' '.join(texts))
        if not english or english.lower() in taken:
            continue
        taken.add(english.lower())
        out[k] = english
    return out


def titles(pages, transliterate):
    chosen = {}
    pages = {k: dict(page, forms=own_forms(page)) for k, page in pages.items()}
    for k, page in pages.items():
        if page['forms']:
            form, why = full_form(page)
            chosen[k] = [form, text_of(page, form), why]
    lexicon = lexicon_of(pages, transliterate)
    cache = {}

    def title_of(text):
        if text not in cache:
            cache[text] = transliterate(text).lower()
        return cache[text]

    # No two pages under one title. A name as written keeps it (it is all the page is); a person it meets
    # there, and every person but the most narrated where people meet, takes a fuller form of his own.
    for _ in range(8):
        holders = defaultdict(list)
        for k, (form, text, why) in chosen.items():
            holders[title_of(text)].append(k)
        taken = set(holders)
        moved = 0
        for title, ids in holders.items():
            if len(ids) < 2 or not title:
                continue
            people = sorted((k for k in ids if pages[k]['person']), key=lambda k: (-pages[k]['mentions'], k))
            stay = None if len(people) < len(ids) else people[0]
            for k in people:
                if k == stay:
                    continue
                page, form = pages[k], chosen[k][0]
                more = fuller(page, form, taken, title_of)
                if more:
                    chosen[k] = [more, text_of(page, more), 'fuller']
                else:
                    # Sunnah.com's nisba for him, where the books vocalize it one way.
                    raw, canon = page['canonical'].split(), page['key'].split()
                    nisba = canon[-1] if raw[-1].startswith('ال') and len(canon) == len(raw) else None
                    if not nisba or nisba in words(form) or nisba not in lexicon or chosen[k][2] == 'nisba' \
                            or is_nisba(chosen[k][1].split()[-1]):
                        continue
                    text = chosen[k][1] + ' ' + lexicon[nisba]
                    if title_of(text) in taken:
                        continue
                    chosen[k] = [form, text, 'nisba']
                taken.add(title_of(chosen[k][1]))
                moved += 1
        if not moved:
            break
    return {k: tuple(v) for k, v in chosen.items()}
