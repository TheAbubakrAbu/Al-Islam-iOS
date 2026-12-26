#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""The backtick in the English hadiths, written as the sign it stands for (2026-12-25).

The translations came with one key, `, doing the work of five signs. In 17,526 places it is:

    ʿ  the letter ʿayn             `Umar, Ka`ba, Nafi`        nearly all of them
    ʾ  the letter hamza            wudoo`, Mu`mineen, Qur`an  the Musnad's translator
    ’  an apostrophe               don`t, the Prophet`s       the Musnad's translator
    “ ” or ‘ ’  quotation marks    He said: `Rise.`           the Musnad, Mishkat and Riyad as-Salihin
    nothing                        `Abdomen, H`Abis           what a find-and-replace of "Abd" and "Abis" left behind

Only the word itself tells them apart, so every word is named here, read by hand; a word no list knows is
reported by `--report` and by the pack pass, never guessed in silence.

What never changes: a letter, the number of words in a text (everything that points into a hadith counts words),
and the search text of a row (the fold drops all of these signs alike). `fixed` is held to that by `check`.

    python3 Scripts/hadith_english_signs.py --report      # what the packs still hold, and any unknown word
    python3 Scripts/transliteration_marks.py --packs      # writes the packs (transliteration_packs.hadith_books)

After a pack has changed: the hadith vocabulary and hadith-all.svec are exported again (they are keyed on the
packs' sizes), and build_hadith_quotes_pack.py and the article builders run again.
"""
import re
import sys
from collections import Counter
from pathlib import Path

TICK = '`'
AYN, HAMZA, APOSTROPHE = 'ʿ', 'ʾ', '’'

# ---------------------------------------------------------------- a tick in front of a word

# English words, and the few Arabic ones that start a quotation: here the tick opens it.
QUOTED = set('''
Who I O There The He No Bring Jibril Muhammad Allah Amin Bismil La Jazak Yarhamuk season Al Welcome You Go My This God
We Son What Certainly Raise When Did It Recite Yes Art Keep Let Nay Rise Woe Your At Enough If Open Peace So State Tell
They Wrap Are Ask Be Blessed Call Clothe Destruction Do Don Get Has Hast In Infidel Inhabitants Intercede Is Job Kill
Labid Leave On Our Retreat Saihan Take Then These Those Thou Where beautiful clouds good intelligence last leave long
moonlit pieces reddish remains should strength that when Whoever And May Say For She That Calmly Put Rather Wudoo and
Come Shall Some Every Guarding Have Show Thus Why All Any Blood But By Glory Madinah Shoot Sit Sprinkle Stay Strive To
here whosoever Accumulation Add Am Before Beware Breaking Catch Climb Cover Deeds Eat Everything Faith Feed Five Follow
From Gold How Hunting Islam Jibreel Last Lord Make Move Or Paradise Praise Prayer Protection Quraish Rawdat Share Should
Silk Silver Something Standing Three Tonight Treat Two Verily Wash Water Were Whether Witness Would Yesterday a after as
but evil if is it lf ls may nor or take the they which whoever will shaver string war broad Aren
'''.split())

# No ʿayn, and no quotation: a stray tick, dropped.
STRAY = {'Abdomen', 'Wisal', 'Dhat', 'Aban', 'say'}

# Words that begin with ʿayn. Every one the packs hold, so that a new one is noticed.
AYN_FIRST = set('''
Umar Abdullah Aisha Abbas Ali Abdur Amr Umra Uthman Asr Urwa Id Abdul Isha Uqba Asim Auf Imran Arafat Utba Abd Ammar Aufa
Azib Adi Ata As Affan Ikrima Aziz AbdurRahman Umrah alā Amra Ubaid Aqaba Abbad Aqil Ala Amri Isa Atiya Itban Uzza
Ubaidullah annī Awali Ukaz alayya Aiyash Aun adada Āfiyah Aishah Ukl Umair Awwam Uraina abduhu ala alaika Abis Amir Ubadah
adhābil ālamīn Eisa Ubaida Umarah abduka arshil Anbar Asi Azim Aẓīm Umara Urfut alaina an anhu aẓīm Abdu Abduhu Abs Arshihi
Umras alaihim alainā alal alamin ibadi ibādak indaka indika āfānī ālimal Aas Abdika Abduka Abida Adba Ajlan Ajlani Alaikum
Alaq Alīm Amiri Ansi Aqib Aqiq Arafa Assal Awf Awrah Ukaim Umais Umr Urfan Utaibah Utbah Uyainah adhābaka adhābin ahdika
ajzi alaihi alaikal alallāh alimtal allamtanī alāniyatī amalik amalī awratī aṣabī ibādika iẓāmī uqūbatika ābidūna āfinī
Abasah Abda Abdal Abdallah Abdi Abdil Abdulla Abdullãh Abdullāh Adawi Adiyy Adl Afiyah Afuww Afuwwun Aiyyash Ajwa Ajwah
AlalFalah Alamin Alasalat Alaykum Alij Alimul Aliya Aliyy Aliyyil Amma Amrah Anaq Anasi Anbari Anzi Aql Arafah Araqa Arj
Arshil Ashira Ashiru Atama Atira Atiyah Atiyya Atma Azīz Aḍud Aẓim Idal Ikrimah Ilaqah Imrān Iqal Izzatillah Ubada
Ubaidat Udhaib Umrat Uqbah Urainah Urwah Usaiya Usba Usra Utban abdika abidun adhabi adhabil adhāban adhābi adhābika
adhābis aduwwan afihi afiyah afwa afāfa ainin aishas aishi alaih alaihis alaikat alainal alainas alaiya alalika alamīn alan
alassala alaykum alimal aliyul aliyyul allimnī allāmul amalalladhī amali amman anni annid annā arshihi arshika asabi atā aza
azlm azza azīmatar aḍudī aẓmī ibadika ibadillahis ibādakaṣ ibādatika ibādih ilma ilmikal ilmin ilminā indak iqābihī ish
izami izza izzati izzatil izzatillāhi iẓamī uhūd umur uqba ādānā āfihi āfinā Atik Iraq Uqaili Abbassaid Ad Afra Ashshar
Irbad Ubaidallah Usfan ama aman anan Abeedah Ubaidah awrah Alqamah Aliyah Aqabah Absi Ainain Awn Een Iyad Ubad Urani umrah
AIqamah Abdah Abdus Aqeel Ashoora Atikah Atiyyah Awanah Eesa Urfutah Uwaim lkrimah uthman lsha Ajfa Ajifa ir
'''.split())

# ---------------------------------------------------------------- a tick inside a word

HAMZA_INSIDE = set('''
Qur`an Mu`mineen Mu`mimeen Maqa`id alMaqa`id Bara`ah Isra`eel Sa`ib Wa`il Za`idah mu`adhdhin mu`addhin mu`dhdhin Ma`idah
Mi`een Mika`eel Na`ilah Suwa`i Ta`i Ta`if as`aluka
'''.split())
DROPPED_INSIDE = {'H`Abis': 'Habis', 'S`Abis': 'Sabis', 'Dagh`Abis': 'Daghabis', 'rak`ah`s': 'rakʿahs'}
AYN_BEFORE_S = {'sa`s'}
HAMZA_BEFORE_S = {'rida`s'}

# ---------------------------------------------------------------- a tick behind a word

AYN_LAST = set('''
Nafi Rafi Wada Akwa Tamattu tamattu Rabi Sa sa Yusha Waki Ruku Baqi Marfu Sami Zar tworak wassi Badī Jāmi Kala Māni Nāfi
Qainuqa Riqa Rāfi Samī Suwa Wida Wāsi arba dda muWada tada waḍa Rubaiyi Jam Baqee Wakee marfoo Ashja Jami Muwarri Rabee
Rufai Ruwa Sabu Sal Uthai tannaffit
'''.split())
HAMZA_LAST = set('''
Asma wudoo Wudoo Isha lsha Nisa Hani fai sai sha kharqa sharqa Ata Bara Batha Haroora Hira Kawwa Yarfa Ghamra Nawwa rida
wala Ajfa Ajifa dua Shuara
'''.split())
DROPPED_LAST = {'i', 'if', 'of', 'there', 'Khakh'}   # An-Nasa’i`. at-Ta’if`. (an act of`)
CLOSED = set('''
Akbar Allah you this anything thereof error mentioned charity evil ghusl prayer son tormented tree voice Day Hell High
Ibraheem Lord Merciful Resurrection ah aloud amusement being believers between burden camelry debts degrees destiny earned
earthquake fire girl guide helpers him ihram kindred know knowledge loins me mood much one people prevail properly senses
serious silk submission succession them today trouble voices yours yourselves shaver string war Quran
'''.split())

# ---------------------------------------------------------------- the quotation marks each book writes

BOTH = 'both'          # the tick opens and closes: “ ”, and ‘ ’ inside another quotation
BY_BOOK = {
    'ahmed': BOTH,
    'abudawud': '‘’', 'bulugh_almaram': '‘’',
    # These close with the straight ' of the rest of their text.
    'mishkat_almasabih': "''", 'riyad_assalihin': "''", 'ibnmajah': "''", 'aladab_almufrad': "''", 'bukhari': "''",
    'tirmidhi': "''", 'muslim': "''",
}

LETTERS = r"[^\W\d_]"
WORD = re.compile(rf"{LETTERS}*(?:`+{LETTERS}*)+")


class Unknown(Exception):
    pass


def _in_word(word, after, before, unknown):
    """The signs of one word's ticks; '\\1' stands for a quotation opened, '\\2' for one closed."""
    lead = len(word) - len(word.lstrip(TICK))
    front, body = word[:lead], word[lead:]
    tail = ''
    if body.endswith(TICK):
        body, tail = body.rstrip(TICK), TICK

    if not body:
        return None                                       # no letters: `quotes` reads its neighbours
    if body == 'O`Umar':
        return '\1' + 'OʿUmar'

    # inside
    if body in DROPPED_INSIDE:
        inside = DROPPED_INSIDE[body]
    elif TICK in body:
        head, _, end = body.partition(TICK)
        if body in HAMZA_INSIDE:
            inside = head + HAMZA + end
        elif body in AYN_BEFORE_S or body in HAMZA_BEFORE_S:
            inside = head + (AYN if body in AYN_BEFORE_S else HAMZA) + end
        elif body == 'A`ishah' or body == 'A`ir':
            inside = head + HAMZA + end
        elif end in ('s', 't') and body.count(TICK) == 1:
            inside = head + APOSTROPHE + end
        else:
            inside = body.replace(TICK, AYN)
    else:
        inside = body

    # in front
    plain, whole = body.split(TICK)[0], body.replace(TICK, '')
    if not front:
        opened = ''
    elif lead > 1:
        opened = '\3' + (AYN if plain == 'A' or plain in AYN_FIRST else '')     # ``That is, ```A'isha
    elif body == 'A`ishah' or body == 'A`ir' or (plain == 'A' and after[:1] in "'’"):
        opened = AYN
    elif plain == 'A':
        opened = '\1'
    elif plain == 'As' and not re.search(r'[Aa]l[- ]+$', before):
        opened = '\1'                                     # `As for him who gives; but `Amr bin al-`As
    elif plain == 'Abu':
        opened = '\1' if before.endswith('saying, ') else ''
    elif plain == 's' and before.endswith(')'):
        opened = APOSTROPHE                               # the Prophet (ﷺ)`s
    elif plain in STRAY:
        opened = ''
    elif plain in AYN_FIRST or plain == 'As':
        opened = AYN
    elif plain in QUOTED:
        opened = '\1'
    else:
        unknown.append(word)
        opened = AYN if plain[:1] in 'AIUEaiueāīū' else '\1'

    # behind
    if not tail:
        closed = ''
    elif whole == 'O' and after.startswith(' U'):
        closed = '\4'                                     # O` Uthman: the ʿ belongs to the next word
    elif whole == 'a' and before.endswith("du'"):
        closed = HAMZA
    elif whole in AYN_LAST:
        closed = AYN
    elif whole in HAMZA_LAST:
        closed = HAMZA
    elif whole in DROPPED_LAST:
        closed = ''
    elif whole in CLOSED:
        closed = '\2'
    else:
        unknown.append(word)
        closed = '\2'
    return opened + inside + closed


def _alone(ticks, before, after, open_now):
    """A tick between two characters that are no letters."""
    last, following = before[-1:], after[:1]
    if last == '-' or (following == ' ' and re.match(r' (?:Abdullah|Asim|Awwam)\b', after)):
        return '\5'                                       # al-` Awwam: the ʿ stands apart from its name
    if following.isdigit() and last == ' ':
        return '' if after.startswith('123') else '\1'    # `0 our Lord; a line number
    spaced_before = not last or last.isspace() or last in '([“:'
    spaced_after = not following or following.isspace()
    if following == '¦':
        return AYN
    if spaced_before and not spaced_after:
        return '\1'
    if spaced_after and not spaced_before:
        return '\2'
    if last == ':' and spaced_after:
        return '\1'
    if spaced_before and spaced_after:
        return '\2' if open_now else '\1'
    return '\2'


def fixed(slug, text, unknown=None):
    """`text` with its ticks written as the signs they stand for. Unknown words are added to `unknown`."""
    if TICK not in text:
        return text
    unknown = [] if unknown is None else unknown
    pieces, at = [], 0
    open_now = False
    for match in WORD.finditer(text):
        before, after = text[:match.start()], text[match.end():]
        written = _in_word(match.group(), after, before, unknown)
        if written is None:
            written = _alone(match.group(), before, after, open_now)
        open_now = True if '\1' in written else False if '\2' in written else open_now
        pieces += [text[at:match.start()], written]
        at = match.end()
    marked = ''.join(pieces) + text[at:]
    marked = marked.replace('\4 U', f' {AYN}U').replace('\5', AYN)
    return _quoted(slug, marked)


def _quoted(slug, text):
    style = BY_BOOK.get(slug, "''")
    if style != BOTH:
        return text.replace('\3', '"').replace('\1', style[0]).replace('\2', style[1])
    text = text.replace('\3', '\1')
    # One reader for “ ” and the ticks together: the outer pair is “ ”, a pair inside it ‘ ’. A pair the
    # translator opened with a tick and closed with ” (or the other way round) comes out whole.
    out, open_marks = [], []
    for at, character in enumerate(text):
        if character in '“\1':
            if open_marks and character == '\1':
                open_marks.append('’')
                out.append('‘')
            else:
                open_marks.append('”')
                out.append('“')
        elif character == '\2':
            out.append(open_marks.pop() if open_marks else '”')
        elif character == '”':
            open_marks.clear()
            out.append('”')
        else:
            out.append(character)
    return ''.join(out)


def check(before, after, fold=None):
    """What `fixed` promises: the same letters, the same words, no tick left."""
    letters = lambda text: re.sub(r"[`'\"“”‘’ʿʾ]", '', text).lower()
    assert letters(before) == letters(after), (before, after)
    assert len(before.split()) == len(after.split()), (before, after)
    assert TICK not in after, after
    if fold:
        assert fold(before) == fold(after), (before, after)


def rows():
    sys.path.insert(0, str(Path(__file__).resolve().parent))
    import reblock_packs as PACKS
    folder = Path(__file__).resolve().parent.parent / 'Resources/Data/Hadith'
    for path in sorted(folder.glob('*.hpk')):
        pack = PACKS.Hpk(path.read_bytes())
        for row, texts in zip(pack.rows, pack.text_rows()):
            for field in (1, 2):
                yield path.stem, row[1], field, bytes(texts[field]).decode('utf-8')


def report():
    unknown, changed, ticks = [], 0, 0
    for slug, number, field, text in rows():
        if TICK in text:
            after = fixed(slug, text, unknown)
            check(text, after)
            changed += 1
            ticks += text.count(TICK)
    print(f'{ticks} ticks in {changed} texts')
    print('unknown words:', dict(Counter(unknown)) or 'none')


if __name__ == '__main__':
    report()
