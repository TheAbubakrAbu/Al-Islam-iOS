#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""One spelling for each Arabic name in the English of the hadiths, in every book (2026-12-25).

The twenty books come from a dozen translators: Huraira, Hurairah, Hurayra; bin, b., ibn; 'Abdur-Rahman, AbdurRahman,
'Abd al-Rahman. Abu, 2026-12-25: yes to "split those names next, and also spell each name the same way in every book
("Abū Hurayrah" everywhere)". It runs after `hadith_english_marks.py`, which only adds marks; this changes letters.

    AbūHurayrah               Abū Hurayrah           joined names come apart
    Huraira, Hurairah         Hurayrah               the app's letters, read from the hadith's own Arabic
    bin, b., Ibn (inside)     ibn
    ʿAbdur-Raḥmān             ʿAbd ar-Raḥmān         and ʿAbdullāh, ʿUbaydullāh in one word
    Abū Saʿīd Al-Khudrī       Abū Saʿīd al-Khudrī    the article small inside a sentence, and as it is said (az-Zubayr)
    bin Abū Ṭālib             ibn Abī Ṭālib          and Banū, but Banī Isrāʾīl
    Mecca, Medina, Zuhr       Makkah, Madinah, Dhuhr
    Abu'l-Qāsim               Abū al-Qāsim           and Dhul-Ḥijjah

What a translator says stays: Moses, Gabriel, Apostle; "the son of"; which word he chose (ṣalāt or prayer), and the
form of it (rakʿah, rakʿāt; ṣalāh, ṣalāt).

`hadith_english_names.json` has every spelling found and the app's, counted over the shelf by `--learn` (each word laid
over the Arabic of its own hadith) and read. `KEEP` and `HAND` correct it. A capitalized word it does not have is laid
over its own hadith once more, vowels aside: "Qatida" and "Hishim" are what a scan made of Qatādah and Hishām.

This moves words: `places` says where each old word went, and whatever points into a hadith by word is moved with it
(`transliteration_packs.hadith_books`).

    python3 Scripts/hadith_english_names.py --show muslim 93
    python3 Scripts/hadith_english_names.py --learn
"""
import bisect
import collections
import json
import multiprocessing
import re
import sys
import unicodedata
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import hadith_english_marks as MARKS  # noqa: E402
import hadith_heading_shape  # noqa: E402
from hadith_english_marks import L, Q, SIGN, plain  # noqa: E402

TABLE = Path(__file__).resolve().parent / 'hadith_english_names.json'
CAP = 'A-ZĀĪŪḤṢḌṬẒ'
A = "'’‘`"                                                 # an apostrophe of any kind


class Text:
    """A text that remembers where each of its first words went."""

    def __init__(self, text):
        self.now = text
        self.starts = [m.start() for m in re.finditer(r'\S+', text)]

    def sub(self, pattern, new):
        """re.sub, with the word starts moved along. `new` is a function of the match; None leaves it."""
        out, at, old = [], 0, self.now
        edits = []                                             # (start, end, new text)
        for m in pattern.finditer(old):
            text = new(m)
            if text is None or text == m[0]:
                continue
            edits.append((m.start(), m.end(), text))
            out += [old[at:m.start()], text]
            at = m.end()
        if not edits:
            return
        self.now = ''.join(out) + old[at:]
        starts, k, moved = [], 0, 0
        for spot in self.starts:
            while k < len(edits) and edits[k][1] <= spot:
                moved += len(edits[k][2]) - (edits[k][1] - edits[k][0])
                k += 1
            if k < len(edits) and edits[k][0] < spot:
                # inside a name that was rewritten: the last words of the old one are the last words of the new
                begin, end, text = edits[k]
                after = len(re.findall(r'(?<=\s)\S', old[spot:end]))
                fresh = [m.start() for m in re.finditer(r'(?<=\s)\S', text)]
                spot = begin + (fresh[-1 - after] if after < len(fresh) else 0)
            starts.append(spot + moved)
        self.starts = starts

    def replaced(self, text):
        """The same words with other letters."""
        if text == self.now:
            return
        assert len(text.split()) == len(self.now.split()), (self.now, text)
        spots = [m.start() for m in re.finditer(r'\S+', self.now)]
        fresh = [m.start() for m in re.finditer(r'\S+', text)]
        self.starts = [fresh[bisect.bisect_right(spots, at) - 1] for at in self.starts]
        self.now = text

    def places(self):
        """For each old word the number of the new one it begins."""
        spots, out, n = [m.start() for m in re.finditer(r'\S+', self.now)], [], 0
        for at in self.starts:
            while n + 1 < len(spots) and spots[n + 1] <= at:
                n += 1
            out.append(n)
        return out


# ---------------------------------------------------------------- read by hand

# Spellings the count gets wrong, or whose neighbour decides: left as they are.
KEEP = set("""has women raa rakʿāt minā dhul illā illallāh illallāhu ill-allāh ill-allāhu ʿarafāt āyāt dhin hadu ii nafl az ladhī qurrāʾ raḥbah yarfaʾ
khallād sallām ilāh tābiʿī ṭalāq raḥm dukh khums muʿallaq wallāhu ṣād ʿan aj il ans uf zir dh bī bi salam nafs wahy wahn mudraj jinān israel said sad sal
ha lahu amir safar wail mani ta ala lman salāma salma safi khubthi ṣalā ata sam qāmat raḥbī mulabbada hiin kall jurf ṣabrah rabi amin muʿāfirī barrāʾ
ʿalā-ṣalāh nabiyu sa'di whe kāl iie iz muriyi arat attāka mahk haml nnushūr tasha-hud ʿalasalat zurra zarra zammara yoḥannas wadda walla watih wahrah
ttammati talh taime tubb tabark suraq ssubḥān shaq shakl shaib shabbi samor sabaut rhm rahba nusb nnār nakhb nadd marya lle lk ladha la'n khatl izza
ile illalla-h illall-ah illa-llahu illa-llah fiya ffī fett ghazwa-t bardi allaq allamu allā izā in an as ar at ad al ash ath adh wal bil lil qad
tufytain arfa'hu buwair adruḥ shajra alatee aladhee dunūbī darmi ḍabī tālqānī allāhu allāhumma lam ṣali ṣalayta kawwāʾ ṣalaita khartu akhartu qala ṣʿed shā shaʾ a'da ʿaʾir a'ir riḍāʾ waṣīla la'm ba'd ḥāj ḥaji atluwahū ḍāli fiy shl saiʾ ghairaḍ""".split())
# Spellings settled by hand.
HAND = dict(pair.split('>') for pair in """dhuhr>dhuhr zuhr>dhuhr ẓuhr>dhuhr dhohr>dhuhr duhr>dhuhr thuhr>dhuhr mecca>makkah makka>makkah mekkah>makkah mekka>makkah
mecea>makkah meccah>makkah meccan>makkan meccans>makkans medina>madinah madina>madinah medinah>madinah madeenah>madinah medinan>madinan medinans>madinans
medinite>madinan medinites>madinans jumua>jumuah jumu'a>jumuah jumu'ah>jumuah jum'ah>jumuah jumuʿa>jumuah jumuʿah>jumuah hadeeth>hadith hadeeths>hadiths
aḥadeeth>aḥādīth allaah>allah allāh>allah alla>allah koran>quran moslem>muslim moslems>muslims mohammed>muḥammad ʿaden>aden talbiya>talbiyah ubai>ubayy
ubay>ubayy ubbay>ubayy ʿidda>ʿiddah hasan>ḥasan ṣaum>ṣawm khuṭba>khuṭbah hadd>ḥadd kunya>kunyah hamd>ḥamd saʿī>saʿy sa'y>saʿy sa'i>saʿy ifāḍa>ifāḍah deen>dīn
faiʾ>fayʾ fai>fayʾ hadi>hady kauthar>kawthar ḥaq>ḥaqq umma>ummah hijra>hijrah ḥuyai>ḥuyayy abu>abū um>umm barra>barrah diya>diyah tawba>tawbah
tauba>tawbah baraka>barakah takbeer>takbīr luʾai>luʾayy sadi>saʿdī haudaj>hawdaj tayy>ṭayyiʾ tai>ṭayyiʾ ruwaiba>ruwaybah ya>yā māriya>māriyah
ooqiyyah>ūqiyyah hudhaili>hudhaylī ʿudhra>ʿudhrah khaṣāṣiyya>khaṣāṣiyah khaṣāṣiyyah>khaṣāṣiyah anbijāniya>anbijāniyyah anbijāniyya>anbijāniyyah
kaaba>kaʿbah ka'ba>kaʿbah ka'bah>kaʿbah kaba>kaʿbah illāllāh>illallāh illallaah>illallāh musaylima>musaylimah mulamasha>mulāmasah sulami>sulamī
hurayraa>hurayrah haroori>ḥarūrī fihri>fihrī buraira>burayrah ḥudaibiya>ḥudaybiyah ḥudaibiyya>ḥudaybiyah ḥudaibiyah>ḥudaybiyah ḥudaibiyyah>ḥudaybiyah
ḥudaybiyyah>ḥudaybiyah ḥudaybiya>ḥudaybiyah hudaibbiyyah>ḥudaybiyah ʿaufā>awfā aufā>awfā abi>abī sheikh>shaykh sheikhs>shaykhs baiʿa>bayʿah baiʿah>bayʿah 'amir>ʿāmir rubb>rabb rubai>rubayyiʿ ubida>ʿubādah khattib>khaṭṭāb khuzaʿima>khuzaymah saburah>sabrah shuʿbi>shaʿbī adiyy>ʿadī
rida>ridāʾ abl>abī subai>ṣubayy sahul>saḥūl kaʿab>kaʿb rabman>raḥmān rahmin>raḥmān maudu>mawḍūʿ ibu>ibn lubaid>labīd banani>bunānī usaiya>ʿuṣayyah mini>minā
sira>siyarāʾ abdulla>ʿabdullāh fathima>fāṭimah fathimah>fāṭimah haraira>hurayrah hurarirah>hurayrah hurariah>hurayrah luai>luʾayy usmah>usāmah najash>najāshī
muzadalifah>muzdalifah ashurah>ʿāshūrāʾ ayeshah>ʿāʾishah jaibir>jābir muisa>mūsā quarish>quraysh ubaiy>ubayy uthaman>ʿuthmān uthamn>ʿuthmān ansiri>anṣārī
yabya>yaḥyā shibab>shihāb qubaisah>qabīṣah razln>razīn aiqama>ʿalqamah mahassab>muḥaṣṣab kuniya>kunyah hadis>hadith jarana>jiʿrānah jirranah>jiʿrānah
hamdika>ḥamdika hamdihi>ḥamdihi hamdik>ḥamdik illalah>illallāh kushanee>khushanī hādy>hādī ʿin>ʿīn ʿaiyash>ʿayyāsh ʿaiyyash>ʿayyāsh ʿusaiya>ʿuṣayyah ʿaiqamah>ʿalqamah mahaiʿa>mahyaʿah shaikh>shaykh shaikhs>shaykhs
ʿabasa>ʿabasah muʿāwiya>muʿāwiyah muʿāwiyya>muʿāwiyah muʿāwiyyah>muʿāwiyah muʿāwīyah>muʿāwiyah amro>ʿamr ʿamro>ʿamr surah>sūrah sura>sūrah sūra>sūrah
sūras>sūrahs suras>sūrahs rakʿa>rakʿah rak'a>rakʿah rak'ah>rakʿah rakʿas>rakʿahs rak'as>rakʿahs rak'ahs>rakʿahs rakʿat>rakʿāt rakaʿāt>rakʿāt rak'at>rakʿāt
wudooʾ>wuḍūʾ sunna>sunnah sunnahs>sunnahs mim>mīm lyman>layman izār>izār zakariyyā>zakariyyā zakariyā>zakariyyā zakariyya>zakariyyā
bukharl>bukhārī zuhrl>zuhrī tirmidhl>tirmidhī khudrl>khudrī abdullab>ʿabdullāh saiʾd>saʿīd saʿid>saʿīd a'isha>ʿāʾishah aisha>ʿāʾishah a'ishah>ʿāʾishah
aishah>ʿāʾishah ʿāʾisha>ʿāʾishah ʿāisha>ʿāʾishah ʿaisha>ʿāʾishah quraishi>qurayshī qurayshi>qurayshī taimi>taymī ismaʿili>ismāʿīlī maula>mawlā maulā>mawlā faṭima>fāṭimah asr>asr ʿasr>asr ʿaṣr>asr
isha>isha ʿisha>isha ʿishāʾ>isha ishāʾ>isha ʿishā>isha duha>duha ḍuḥā>duha jumuah>jumuah madinah>madinah makkah>makkah quran>quran qurʾān>quran qurʾan>quran
quranic>quranic qurʾānic>quranic allaahu>allāhu allaahumma>allāhumma
aus>aws khair>khayr moosa>mūsā da'ud>dāwūd waleed>walīd hakeem>ḥakīm soorah>sūrah soorahs>sūrahs huyay>ḥuyayy luhai>luḥayy buhair>baḥīr huzali>hudhalī dail>dīl
mansoor>manṣūr qumair>qamīr bait>bayt ʿadiyy>ʿadī jaizah>jāʾizah qulais>quʿays dhuwaib>dhuʾayb shuraib>shurayḥ khadji>khadīj jaun>jawn aal>āl zain>zayn
hathama>ḥathmah jadila>jadīlah salaam>salām haidam>hayṣam zakwan>dhakwān uzair>ʿuzayr shadeed>shadīd hurariya>ḥarūriyyah hurairahu>hurayrah
aishan>ʿāʾishah aishsh>ʿāʾishah usaidi>usayyidī qayyoom>qayyūm tahreem>taḥrīm quraan>quran ansaar>anṣār mushrikoon>mushrikūn ameer>amīr muzam>muzanī
abullah>ʿabdullāh kareem>karīm bareed>barīd khallas>khilās hujari>hajarī tamii>taymī diyya>diyah""".split())
# Recitation: a word of the Arabic whose own English twin would be read as a name.

LEARNED = json.loads(TABLE.read_text()) if TABLE.exists() else {}
SPELLED = dict(LEARNED.get('spelled', {}))
# A word that is spelled as the app does already.
PLAINLY = set(LEARNED.get('names', [])) | {MARKS.norm(w).strip("'").replace("'", '') for w in [*SPELLED.values(), *HAND.values()]}
# People's and places' names (not things: ḥajj, sūrah), without marks: what may stand before "ibn".
NAMES = set(LEARNED.get('names', []))


def key(word):
    """How a word is looked up: small letters, its marks, any apostrophe as '."""
    return re.sub(f'[{A}]', "'", word.lower())


def spelling(word):
    low = key(word)
    if low in HAND:
        return HAND[low]
    if low in KEEP:
        return ''
    return SPELLED.get(low, '') or diphthongs(low)


DIPHTHONG = re.compile(rf"(?<=[{L}ʿʾ])a([iu])(?=[b-df-hj-np-tv-zṣḍṭẓḥʿʾ]|$)")


def diphthongs(word):
    """shaiʾin: shayʾin. For a word that is Arabic by its marks and that no hadith's Arabic settled."""
    if not (MARKS.MARK.search(word) or 'ʿ' in word or 'ʾ' in word):
        return ''
    new = DIPHTHONG.sub(lambda m: 'a' + {'i': 'y', 'u': 'w'}[m[1]], word)
    return new if new != word else ''


def cased(old, new):
    """`new` with the capital of `old`."""
    first = next((c for c in old if c.isalpha() and c not in SIGN), '')
    if not first.isupper():
        return new
    at = next(n for n, c in enumerate(new) if c.isalpha() and c not in SIGN)
    return new[:at] + new[at].upper() + new[at + 1:]


def named(word):
    """Whether a word is a person's or a place's name."""
    core = word.strip(" \t\n.,;:!?()[]{}\"“”*" + A)
    if not core or not (core.lstrip(SIGN)[:1].isupper() or core[:3].lower() in ('al-', 'an-', 'as-', 'ar-', 'ad-', 'az-', 'at-', 'aṣ-', 'aṭ-', 'aḍ-') or core[:4].lower() in ('ash-', 'ath-', 'adh-')):
        return False
    low = plain(core.split('-')[-1]).lower().translate({ord(c): None for c in Q})
    return low in NAMES


def alone(core, stuck='b'):
    """Whether "Mahmudb." is Mahmud b.: the name is known without its b, and not with it."""
    def known(word):
        return MARKS.norm(spelling(word) or word).strip("'").replace("'", '') in NAMES
    return known(core) and not known(core + stuck)


# ---------------------------------------------------------------- joined names come apart
# ("in Rajab. Abū Bakr" is the month and a new sentence, not Rajāʾ ibn)

ENGLISH = 'to from may ask and when that of by the said son on with for in is he The From will told upon let'.split()
GLUE = [
    (re.compile(rf"(?<![\w{A}\-])(Abū|Abī|Abu|Abi|Ibn|Umm|Banū|Banī|Banu|Bani|Bint|Bin|bin|ibn|bint)(?=[ʿ{A}]?[{CAP}][{L}{Q}])"), lambda m: m[1] + ' '),
    (re.compile(rf"(?<![\w{A}\-])({'|'.join(ENGLISH)})(?=[ʿ{A}]?[{CAP}][{L}{Q}]{{2}})"), lambda m: m[1] + ' '),
    (re.compile(rf"(?<![\w{A}\-])O[{A}](?=ʿ[{CAP}])"), lambda m: 'O '),
    (re.compile(rf"(?<![\w{A}\-])([Aa]l|[Aa]r|[Aa]z|[Aa]s|[Aa]n|[Aa]d|[Aa]t|[Aa]sh)(?=(?P<x>[{CAP}][a-zāīū]{{2,}}))"),
     lambda m: m[1] + (' ' if MARKS.english(m['x'].lower()) and m['x'].lower() not in NAMES else '-')),
]
GLUE.append((re.compile(rf"(?<![\w])([{CAP}][{L}{Q}]+)b\. (?=[ʿ{A}]?[{CAP}])"), lambda m: m[1] + ' ibn ' if m[1] != 'Raja' and alone(m[1]) else None))
GLUE.append((re.compile(rf"(?<![\w])([ʿ{A}]?[{CAP}][{L}{Q}]{{2,}})(?=(?:said|reported|narrated)(?![\w]))"), lambda m: m[1] + ' ' if alone(m[1], "said") else None))
GLUE.append((re.compile(r"(?<=ʿAbd[ui][rl]-)[a-zḥ]"), lambda m: m[0].upper()))
SUNS = 'sh|th|dh|[lrnszdtṣḍṭẓ]'
X = rf"([ʿ{A}]?)(?=([{CAP}ʿ][{L}{Q}]+))"                  # a name that follows


def article(name, big=False):
    """The article before a name, as it is said."""
    head = name.lstrip(Q).lower()
    sun = head[:2] if head[:2] in ('sh', 'th', 'dh') else head[:1]
    return ('A' if big else 'a') + (sun if re.fullmatch(SUNS, sun) else 'l') + '-'


def fits(sound, name):
    """Whether the letter before a name is the article's: "Abu'z-Zubair", not "Abu Dawud"."""
    return sound.lower() in ('l', plain(article(name)[1:-1]), article(name)[1:-1])


def quote(m):
    """The quotation mark a name opens with: "'Umm al-Muʾminīn, what". Before "Eid" it is the ʿ,
    and in "Narrated 'Umm al-ʿAlāʾ" it is nothing at all."""
    no = m['h'].lower() in ('eid', 'ʿīd') or m.string[:m.start()].endswith('Narrated ')
    return m[0][0] if m[0][0] in A and not no else ''


def joined(head):
    return lambda m: f"{head(m)} {article(m['x'])}" if fits(m['s'], m['x']) else None


F = rf"(?=[ʿ{A}]?(?P<x>[{CAP}][{L}{Q}]+))"
ABD = re.compile(rf"(?<![\w\-])[ʿ{A}]?[Aa]bb?dd?(?:(?:[ -]*[aeiuAU]?|[aeiu][{A}])(?P<s>{SUNS})(?:[ -]+|(?=[{CAP}ʿ{A}])))" + F)
ABDALLAH = re.compile(rf"(?<![\w\-])[ʿ{A}]?(Abd|Ubaid|Ubayd)[\s\-]*[ui]?['’]?(?:[ -]?l)?[\s\-]*(?:[Aa]ll[aā]h?|[Uu]ll[aā]h|ll[aā]h)(?![\w])")
ABU = re.compile(rf"(?<![\w\-])(?P<h>Ab[ūuīi]|Ban[ūuīi])(?:[ {A}\-]*[aAuU]?)(?P<s>{SUNS})(?:[ -]+|(?=[{CAP}ʿ{A}]))" + F)
DHU = re.compile(rf"(?<![\w\-])(?P<h>[Dd]h)[ūu][ {A}\-]*(?:a|u)?(?P<s>l)[ {A}\-]*" + F)
HEADS = ("Umm|Ba[iy]t|La[iy]lat|Masjid|Yawm|Yaum|Dār|Dar|[AĀāa]yat|Sūrat|Kitāb|Zakāt|Ṣadaqat|Am[īi]r|Ameer|Jamrat|Dhāt|Ṣalāt|Ḥajjat|"
         "Hajjat|Eid|ʿĪd|Ahl|Takbīrat|Bāb|Jabal|Baqīʿ|Rūḥ|Khātam|Iblīs|Ḥizb|Miftāḥ|Fatḥ|Ḥajar|Ḥajr")
UL = re.compile(rf"(?<![\w\-])[ʿ{A}]?(?!Amir al-Juh)(?P<h>{HEADS})(?:[ -][aAuU]?|[ui])(?P<s>{SUNS})[ -]+" + F, re.I)
OWN_HEAD = {'bait': 'Bayt', 'lailat': 'Laylat', 'dar': 'Dār', 'yaum': 'Yawm', 'ayat': 'Āyat', 'aayat': 'Āyat', 'eid': 'ʿĪd', 'ameer': 'Amīr', 'amir': 'Amīr', 'hajjat': 'Ḥajjat'}
SPACE = re.compile(rf"(?<![\w\-{A}])(?P<a>[Aa]l|AL|[Aa]r|[Aa]sh|[Aa]z|aṣ|aḍ|aṭ|ad) (?=[ʿ{A}]?(?P<x>[{CAP}][{L}{Q}\-]+))")
GAP = re.compile(rf"(?<![\w\-])([Aa][lrsnzdtṣḍṭẓ]h?)- +(?=[ʿ{A}]?[{CAP}])")
FAMILY = set('imran firawn firaun muhammad ibrahim dawud yasin lut yaqub jafar aqil'.split())
TASHAHHUD = re.compile(r"(?<!\w)([Tt])ashah-hud(?!\w)")
HYPHEN = re.compile(rf"(?<![\w\-])(Abū|Abī|Abu|Abi|Umm|Um|Ibn|ibn|bin)(?:- ?| -)(?=[ʿ{A}]?[{CAP}])")


def spaced(m):
    low = plain(m['x']).lower().translate({ord(c): None for c in Q})
    if not fits(m['a'][1:], m['x']):
        return None
    if m['a'].lower() == 'al' and low in FAMILY:
        return 'Āl ' if m['a'][0] == 'A' or not low else 'Āl '
    if low in NAMES or low in MARKS.PLAIN or MARKS.MARK.search(m['x']) or m['a'][0] == 'A' and len(low) > 3:
        return m['a'][0] + m['a'][1:].lower() + '-'
    return None


# ---------------------------------------------------------------- the words

# Words a guess must leave alone: they are right as they are, or say something else.
SURE = set("""armenia tashahhud tashahud istaghfir muhsin muhram ghusl sulama khattib hadair muqlat mursal kanz karm jannib muhajjalun sumur khulasah muddakir mishar mashur mushir sarat hubula rabbuna zafar fasiq zahra sakkin malaika abrahima suhba
muzayni sallam mujahidun fasiqun ashariyun muyassir mushrik hutami istibraq istabriq janada""".split())


def near(word, table, limit=2.4):
    """The one Arabic word of this hadith with the same consonants, whatever vowels a scan gave the Latin."""
    low = MARKS.norm(word)
    if len(low) < 4 or low.replace("'", '') in SURE or low in PLAINLY or min(len(k) for k in MARKS.lkeys(word)) < 3:
        return ''
    found = {}
    for k in MARKS.lkeys(word):
        for us in table.get(k, {}):
            cost, _, own = MARKS.align(low, us)
            if cost <= limit and found.get(own, 9) > cost and MARKS.norm(own).strip("'").replace("'", '') in NAMES:
                found[own] = cost
    best = sorted(found, key=found.get)
    if len(best) == 1 or best and found[best[1]] - found[best[0]] > .25:
        return best[0]
    return ''


ARTICLE = re.compile(rf"(?<![\w\-ʿʾ])(?P<a>[AaUuEe])(?P<s>{SUNS}|)-+(?P<q>[ʿ{A}]?)(?P<x>[{L}][{L}{Q}]*)", re.I)
OPENING = re.compile(r"(?:^|[.?!:;\"“”(\[{*\n—/]|[.?!]['’”])\s*['‘“\"]?$")
START = re.compile(r"(?:^|(?:\w{4,}|[)\]”\"’'])[.?!][\"”’)]?\s|\n)\s*[\"“‘(]?$")
IBN = re.compile(rf"(?<![\w.{A}\-])(?P<b>bin|Bin|BIN|b\.|B\.|b|bn|Bn|ben|Ben|Ibn|ibn|IBN|ibnn|bint|Bint|BINT|bt\.|bte)(?P<g>[ \n]+)(?=[ʿ{A}(]?(?P<x>[{L}][{L}{Q}\-]*))")
SMALL = re.compile(r"^(?:[Aa][lrnszdtṣḍṭẓ]h?-|[Ii]bn$|[Aa]b[ūī]$|[Uu]mm$)")


def before(m):
    """The word before a match, '' at the start of a line."""
    found = re.search(r"(\S+)[ ]*\n?[ ]*$", m.string[max(0, m.start() - 40):m.start()])
    return found[1] if found else ''


def opens(prev):
    """Whether a name begins after this word: "from Ibn ʿUmar"."""
    return bool(re.fullmatch(r"[a-z]{2,}|Narrated|And|From|That", prev)) and MARKS.english(prev) and prev not in ('bakr', 'malik', 'sahl', 'mah', 'bint', 'umm')


def child(m):
    word, prev, next_ = m['b'], before(m), m['x']
    follows = named(next_) or next_[:1].isupper() or bool(SMALL.match(next_)) or next_[0] in SIGN or m.string[m.end():m.end() + 1] in 'ʿ' + A
    if not follows or next_ in ('He', 'She', 'I', 'The', 'A', 'It', 'They', 'We', 'You', 'And', 'In', 'If', 'O'):
        return None
    girl = word.lower() in ('bint', 'bt.', 'bte')
    ends = prev[-1:] in '.?!:;"”' and not re.search(r'\bb\.$', prev)
    after = named(prev) and not ends and prev[-1:] not in ',)]'
    if word == 'B.' and not after:
        return 'Banū' + m['g']
    if word == 'b' and not after:
        return None
    if girl:
        return ('bint' if after or word not in ('Bint', 'BINT') else 'Bint') + m['g']
    if word in ('Ibn', 'ibn', 'IBN', 'ibnn'):
        if after:
            return 'ibn' + m['g']
        if word == 'ibn' and opens(prev):
            return 'Ibn' + m['g']
        return ('Ibn' if word[0] == 'I' else 'ibn') + m['g']
    if not prev or ends or opens(prev):
        return ('Ibn' if word[0] in 'bB' else word) + m['g']
    return 'ibn' + m['g']


ABI = re.compile(rf"(?<![\w{A}\-])Ab(?P<v>[ūī])(?= [ʿ{A}]?(?P<x>[{L}][{L}{Q}\-]*))")
OWNS = set('ibn bint sunan jāmiʿ musnad kitāb ʿan mawlā li min ṣaḥīḥ bin b. bani umm akhi yā ʿalā ilā'.split())
BANU = re.compile(r"(?<![\w\-])[Bb]an[ūīui](?= )")
LAHM = re.compile(rf"(?<![\w\-])['‘]?[AĀ]b[īū]['’]? ?(?:al|Al|ul|'l)?[- ]?(?=Laḥm)")
UBAYY = re.compile(r"(?<![\w\-])['‘ʿ]?Abī (?=ibn (?:Kaʿb|Khalaf|ʿUmārah?|ʿImārah?)\b)")
AS = re.compile(rf"(?<=al-)(?<=[ni] al-)['’‘`ʿ]*A{{1,2}}[sṣ](?![\w])")
DUHA = re.compile(r"(?<![\w\-])([Aa])[dḍl]-(?:Duha|Ḍuḥā)(?!\w)")                                # the prayer alone is Duha, plain
BI = re.compile(r"(?<![\wʿʾ])([Bb])ī (?=[\w'‘’])(?!(?:wa|fa|illā|min|fī|mā|lā|in|inna|idh|idhā)\b)")       # "bi ḥamdika", not بي
EID = re.compile(r"(?<![\w\-ʿ])[Ii]d(?= al-(?:Fiṭr|Aḍḥā))")
MADINAH = re.compile(r"(?<![\w\-])[Aa]l-(?=Madinah\b(?! al-Mu| an-Na))")


# What a neighbour settles, read by hand against the Arabic of its hadith: a name cut in two or run into the next word,
# and the letters a scan mistook.
SETTLED = [(re.compile(pattern), new) for pattern, new in (
    (r"\b(?:Sa|Saʿ|Ṣāʿ)['’]? ?['’]?eed\b", "Saʿīd"), (r"\b(Ab[ūī]) Dhar\b", r"\1 Dharr"), (r"(?<=\b[Ii]bn )['‘’](?=Aws\b)", ""),
    (r"\b(ibn) Ḥayya\b", r"\1 Ḥayyah"), (r"\b(ibn) Salāma\b", r"\1 Salāmah"), (r"\bBanū' Salāma\b", "Banū Salimah"), (r"\bUmm Salma\b", "Umm Salamah"),
    (r"\b(ibn) Suh['’]aib\b", r"\1 Shuʿayb"), (r"\bʿAbud-Dardāʾ", "Abū ad-Dardāʾ"), (r"\b(ibn) Noon\b", r"\1 Nūn"), (r"\bʿAbd (?=Shurayḥ\b)", "Abū "),
    (r"\bDh[īa]-?l?- ?(?=Qaʿdah|Ḥijjah)|\bDhī (?=Qaʿdah)|\bDhul-Al (?=Ḥijjah)", "Dhul-"), (r"\b(ibn Abī) Shaib\b", r"\1 Shabīb"),
    (r"\bRāfiʿ '(?:bin|ibn) ", "Rāfiʿ ibn "), (r"\bRafi'(?:bin|ibn) ", "Rāfiʿ ibn "), (r"\bal-Barāʾ '(?:bin|ibn) ", "al-Barāʾ ibn "), (r"\bBara'(?:bin|ibn) ", "al-Barāʾ ibn "),
    (r"\bRabi'(?:bin|ibn) ", "ar-Rabīʿ ibn "), (r"'?\bAta'(?:bin|ibn) ", "ʿAṭāʾ ibn "), (r"\bAnas '(?:b\.|ibn) ", "Anas ibn "),
    (r"(?<=[\wʿʾ] )b\.['’]? ?(?=ʿ)", "ibn "), (r"\bʿAbdullāh b, ", "ʿAbdullāh ibn "), (r"\bʿAbdullāh b\. 'And ", "ʿAbdullāh ibn ʿAmr "),
    (r"\bbin \(masʿūd\)", "ibn (Masʿūd)"), (r"\bbin muḥayrīz\b", "ibn Muḥayrīz"), (r"\bbin dīnār\b", "ibn Dīnār"), (r"\b(?:bin|ibn) A1-", "ibn al-"),
    (r"\bbin (?=\[Abī\])", "ibn "), (r"--Abū(?=Bakr\b)", "--Abū "), (r"\bʿAbdul ar-", "ʿAbd ar-"), (r"\bʿAbdur\. (?=Raḥmān)", "ʿAbd ar-"),
    (r"\bNazi'", "Nāfiʿ"), (r"\bal-(M|m)uʾ?mi(?:meen|nim)\b", r"al-\1uʾminīn"), (r"\bMu['’]ta\b", "Muʾtah"), (r"\bl[aā] mu['’]ta(?= [Ll]ima\b)", "lā muʿṭiya"), (r"\bṢalā'(?=\.| calling)", "Salʿ"), (r"\bat-TamiI\b", "at-Taymī"), (r"\bJath-thama\b", "Jaththāmah"), (r"\b[Ii]bn-jamīl\b", "Ibn Jamīl"),
    (r"\babū-Said\b", "Abū Saʿīd"), (r"\bAhlal-Ba[iy]t\b", "Ahl al-Bayt"), (r"\bBa[iy]t-ul ?Maqdis\b", "Bayt al-Maqdis"), (r"\b(Zayn|Zain)(?: a|-u)l[- ]?['ʿ]?[AĀ]b[iī]d[iī]n\b", "Zayn al-ʿĀbidīn"),
    (r"\bThaniyyat-?[uai]l-(?=Wadāʿ)", "Thaniyyat al-"), (r"\bSidrat-ul-", "Sidrat al-"), (r"\bZakatul-", "Zakāt al-"), (r"\bSa[dl]aqatul[- ](?=Fiṭr)", "Ṣadaqat al-"),
    (r"\bFa(?:tihat[iu]l|ithat-al)-(?=Kitāb)", "Fātiḥat al-"), (r"\bJamratal-", "Jamrat al-"), (r"\bDhatul-", "Dhāt al-"), (r"\bUmratul-", "ʿUmrat al-"),
    (r"\bSalatul-(?=Wusṭā)", "Ṣalāt al-"), (r"\bBai['’]atul-(?=Riḍwān)", "Bayʿat ar-"), (r"\bLailatal-", "Laylat al-"), (r"\bSoorat[aiu]([lnrst])[- ]", r"Sūrat a\1-"),
)]


# An apostrophe that stood for ʿ, or for nothing, and the names a scan broke behind it. Each was read against the Arabic of
# its hadith. A word a quotation can open with ("'As for him", "'Abū Bakr is a softhearted man") needs a neighbour.
STRAYS = {
    'Amr': 'ʿAmr', 'Amir': 'ʿĀmir', 'Id': 'ʿĪd', 'ID': 'ʿĪd', 'Ās': 'ʿĀṣ', 'Is-ḥaqq': 'Isḥāq', 'Umras': 'ʿUmras', 'Absi': 'ʿAbsī',
}
AFTER_NAME = {
    'As': 'ʿĀṣ', 'Amīr': 'ʿĀmir', 'Amit': 'ʿĀmir', 'Amrī': 'ʿĀmir', 'Amair': 'ʿĀmir', 'Thamir': 'ʿĀmir', 'All': 'ʿAlī', 'Adb': 'ʿAbd', 'Abdin': 'ʿAbd',
    'Arm': 'ʿAmr', 'Amar': 'ʿAmr', 'Uamr': 'ʿAmr', 'Umr': 'ʿUmar', 'Umat': 'ʿUmar', 'Uthbah': 'ʿUtbah', 'Utabah': 'ʿUtbah', 'Uqabah': 'ʿUqbah', 'Uqb': 'ʿUqbah',
    'Elsa': 'ʿĪsā', 'Awaajah': 'ʿAwsajah', 'Awanahand': 'ʿAwānah and', 'Uwana': 'ʿAwānah', 'Awina': 'ʿAwānah', 'Urubah': 'ʿArūbah', 'Lirwah': 'ʿUrwah',
    'Izza': 'ʿAzzah', 'Ujara': 'ʿUjrah', 'AbduIlah': 'ʿAbdullāh', 'Abdullsh': 'ʿAbdullāh', 'Adbullah': 'ʿAbdullāh', 'Abdullas': 'ʿAbdullāh', 'Assil': 'ʿAssāl',
    'Ubaidan': 'ʿUbaydah', 'Ukamis': 'ʿUkāmis', 'Amira': 'ʿAmīrah', 'Iban': 'ʿIbdān', 'Anf': 'ʿAwf', 'Ammir': 'ʿAmmār', 'Allaq': 'ʿAllāq', 'Umaish': 'ʿUmays',
    'Uyanah': 'ʿUyaynah', 'Imaran': 'ʿImrān', 'Adbul-ʿAzīz': 'ʿAbd al-ʿAzīz', 'Adur-Raḥmān': 'ʿAbd ar-Raḥmān', 'Aʿraj': 'al-Aʿraj',
}
AFTER_ARTICLE = {
    'As': 'ʿĀṣ', 'as': 'ʿĀṣ', 'Aar': 'ʿĀṣ', 'arus': 'ʿArūs', 'Arus': 'ʿArūs', 'Anbar': 'ʿAnbar', 'Adda': 'ʿAddāʾ', 'Aqbah': 'ʿAqabah', 'Ajilan': 'ʿAjlān', 'Abhas': 'ʿAbbās',
    'Abass': 'ʿAbbās', "A'bbas": 'ʿAbbās', 'Urs': 'ʿUrs', 'Ammi': 'ʿAmmī', 'Ami': 'ʿAmmī', 'Anbas': 'ʿAnbas', 'Absi': 'ʿAbsī', 'Iryan': 'ʿUryān', 'Ukki': 'ʿAkkī', 'Ailya': 'ʿĀliyah',
    'Arab': 'ʿArab', 'arab': 'ʿArab', 'Arish': 'ʿArīsh', 'Uzzi': 'ʿUzzā', 'Alā': 'ʿAlāʾ', 'Al': 'ʿAlāʾ', 'Azlz': 'ʿAzīz', 'Abadi': 'ʿAbdī', 'Adbi': 'ʿAḍbāʾ', 'Adawf': 'ʿAdawī',
    'Ajam': 'ʿAjam', 'aqd': 'ʿuqad', 'Uqd': 'ʿUqad', 'ani': 'ʿānī', 'anan': 'ʿanān', 'amma': 'ʿāmmah', 'abā': 'ʿabāʾ',
}
# The letters a scan mistook in a well known name, after "ibn", "Abū" and the like. The Arabic of each hadith has the name.
SCANS = {
    'Abzi': 'Abzā', 'ad-Dardh': 'ad-Dardāʾ', 'al-Ghani': 'al-Ghanī', 'A-Khaṭṭāb': 'al-Khaṭṭāb', 'al-Kattab': 'al-Khaṭṭāb', 'al-Kbattab': 'al-Khaṭṭāb',
    'al-Khatttab': 'al-Khaṭṭāb', 'al-Khaṭab': 'al-Khaṭṭāb', 'al-Kkattab': 'al-Khaṭṭāb', 'ar-Rhattab': 'al-Khaṭṭāb', 'al-Malib': 'al-Malīḥ',
    'al-Maghaffal': 'al-Mughaffal', 'al-Mindhir': 'al-Mundhir', 'al-Mundhar': 'al-Mundhir', 'al-Muakadir': 'al-Munkadir', 'al-Musayyabi': 'al-Musayyab',
    'al-Musayyub': 'al-Musayyab', 'al-Muthanni': 'al-Muthannā', 'al-Qisim': 'al-Qāsim', 'Utbiyya': 'al-Utbiyyah', 'al-Walld': 'al-Walīd',
    'al-Yuman': 'al-Yamān', 'al-Haqiq': 'al-Ḥuqayq', 'al-Hajib': 'al-Ḥājib', 'al-Hirith': 'al-Ḥārith', 'ar-Razziq': 'ar-Razzāq', 'ar-Razāq': 'ar-Razzāq',
    'ar-Rahaman': 'ar-Raḥmān', 'ar-Rahan': 'ar-Raḥmān', 'ar-Rahma': 'ar-Raḥmān', 'ar-Rahmaan': 'ar-Raḥmān', 'ar-Rahrman': 'ar-Raḥmān',
    'ar-Raman': 'ar-Raḥmān', 'ar-Reḥmān': 'ar-Raḥmān', 'Alqam': 'Arqam', 'Arqan': 'Arqam', 'as-Samt': 'as-Simṭ', 'Abyub': 'Ayyūb',
    'Ayyb': 'Ayyūb', 'as-Samat': 'aṣ-Ṣāmit', 'as-Samil': 'aṣ-Ṣāmit', 'as-Simit': 'aṣ-Ṣāmit', 'Baker': 'Bakr', 'Bark': 'Bakr', 'Barzat': 'Barzah',
    'Bushr': 'Bishr', 'Buradah': 'Burdah', 'Buhayanah': 'Buḥaynah', 'Dbarr': 'Dharr', 'Dharrr': 'Dharr', 'DawQd': 'Dāwūd', 'Dawad': 'Dāwūd', 'Dinr': 'Dīnār',
    'Sinar': 'Dīnār', 'Bisham': 'Hishām', 'Harayrah': 'Hurayrah', 'Ibrahlm': 'Ibrāhīm', 'Ibrahm': 'Ibrāhīm', 'Ishiq': 'Isḥāq', 'Jahal': 'Jahl',
    'Jabsh': 'Jaḥsh', 'Jahash': 'Jaḥsh', 'Jubir': 'Jubayr', 'Jundah': 'Jundab', 'Jurayi': 'Jurayj', 'Jabi': 'Jābir', 'Khabbāba': 'Khabbāb', 'Khadi': 'Khadīj',
    'Khadlj': 'Khadīj', 'Kalaf': 'Khalaf', 'Khalād': 'Khallād', 'Lahad': 'Lahab', 'Makharamah': 'Makhramah', 'Makramah': 'Makhramah', 'Massud': 'Masʿūd',
    'Musʿūd': 'Masʿūd', 'Maqal': 'Maʿqil', 'Maʿqal': 'Maʿqil', 'Maʿādh': 'Muʿādh', 'Muʿad': 'Muʿādh', 'Muahammad': 'Muḥammad', 'Muammad': 'Muḥammad',
    'Mutlim': 'Muṭʿim', 'Majar': 'Mājah', 'Maik': 'Mālik', 'Mali': 'Mālik', 'Milik': 'Mālik', 'Masa': 'Mūsā', 'Musad': 'Mūsā', 'Must': 'Mūsā', 'Nusa': 'Mūsā',
    'Nawafal': 'Nawfal', 'Nuʿam': 'Nuʿaym', 'Oays': 'Qays', 'Qasis': 'Qays', 'Wais': 'Qays', 'Oilabah': 'Qilābah', 'Quhaifah': 'Quḥāfah', 'Raḥm': 'Ruhm',
    'Rāfiʿi': 'Rāfiʿ', 'Sahal': 'Sahl', 'Sahi': 'Sahl', 'Saliim': 'Salām', 'Sulamah': 'Salāmah', 'Saluil': 'Salūl',
    'Samurrah': 'Samurah', 'Sumarah': 'Samurah', 'Salid': 'Saʿīd', 'Saqd': 'Saʿīd', 'Shaihab': 'Shihāb', 'Shilab': 'Shihāb', 'Sulam': 'Sulaym',
    'Sinn': 'Sīrīn', 'Habit': 'Thābit', 'Tabit': 'Thābit', 'Thabjt': 'Thābit', 'Umuyyah': 'Umayyah', 'Ummah': 'Umāmah', 'Umāmat': 'Umāmah', 'Wabb': 'Wahb',
    'Yasa': 'Yasār', 'Yaser': 'Yasār', 'Yazld': 'Yazīd', 'Yali': 'Yaʿlā', 'Yahyi': 'Yaḥyā', 'Yaya': 'Yaḥyā', 'Yaunus': 'Yūnus', 'Ziad': 'Ziyād',
    'Abas': 'ʿAbbās', 'Abba': 'ʿAbbās', 'Abbbas': 'ʿAbbās', 'Abbes': 'ʿAbbās', 'Abbis': 'ʿAbbās', 'Alfan': 'ʿAffān', 'Afrah': 'ʿAfrāʾ', 'Ajilan': 'ʿAjlān',
    'ʿUtban': 'ʿItbān', 'Uliyya': 'ʿUlayyah', 'Uar': 'ʿUmar', 'Urmar': 'ʿUmar', 'Urnar': 'ʿUmar', 'Vmar': 'ʿUmar', 'Amarah': 'ʿUmārah', 'Uyainab': 'ʿUyaynah',
    'Haim': 'Ḥakīm', 'Ḥamzat': 'Ḥamzah', 'Hambal': 'Ḥanbal', 'Barb': 'Ḥarb', 'Hard': 'Ḥarb', 'Herb': 'Ḥarb', 'Haran': 'Ḥarām', 'Harh': 'Ḥarām',
    'Harim': 'Ḥarām', 'Hiram': 'Ḥarām', 'Habab': 'Ḥubāb', 'Habbab': 'Ḥubāb', 'Hujayr': 'Ḥujayr', 'Hajr': 'Ḥujr', 'Hajib': 'Ḥājib', 'Htim': 'Ḥātim',
    'Sard': 'Ṣurad', 'Tallah': 'Ṭalḥah',
}


def either(table):
    return '|'.join(sorted(map(re.escape, table), key=len, reverse=True))


STRAY = [(re.compile(pattern), new) for pattern, new in (
    (rf"(?<!\w)[{A}]Is-ḥaqq-Ash-", "Isḥāq ash-"), (rf"\b([Ss][aā][hḥ]ib al-)[{A}]aqd\b", r"\1ʿaqd"), (rf"(?<![\w{A}])[{A}](?P<w>{either(STRAYS)})(?![\w])", STRAYS),
    (rf"(?P<b>\b(?:[Ii]bn|[Bb]in|[Bb]int|Abū|Abī) (?:Abī )?)[{A}](?P<w>{either(AFTER_NAME)})(?![\w\-])", AFTER_NAME),
    (rf"(?P<b>\b(?:[Ii]bn|[Bb]int|Abū|Abī|Umm|Narrated|ʿAbd) )[{A}]?(?P<w>{either(SCANS)})(?![\wʿʾ\-])", SCANS),
    (rf"(?P<b>\b[Aa]l-)[{A}]+(?P<w>{either(AFTER_ARTICLE)})(?![\w\-])(?P<e>['’]?)(?=(?P<n>.?))", AFTER_ARTICLE),
    (rf"\b(al-)As\b(?!['’])", r"\1ʿĀṣ"), (r"\bʿAmr al-ʿĀṣ\b", "ʿAmr ibn al-ʿĀṣ"), (rf"(daughter of|work for) [{A}]As(?= ibn\b)", r"\1 al-ʿĀṣ"),
    (r"\b(ibn) ʿĀṣ\b", r"\1 al-ʿĀṣ"), (r"\b([Aa]l-ʿAlā)(?:['’](?!s\b)|(?![\wʿʾ]))", r"\1ʾ"), (r"\bʿAbd ar-Rabmin\b", "ʿAbd ar-Raḥmān"), (rf"\bṬufayl [{A}]Amīr\b", "Ṭufayl ʿĀmir"),
    (rf"[{A}]Abū (?=(?:ibn Zam|ibn ʿAdī|Shams|Yagh|al-Aʿlā|al-Malik|al-Qays|al-Ashhal|al-Aslihal|al-Wārith|ar-Raḥmān al-Mu))", "ʿAbd "), (r"\bal-Aslihal\b", "al-Ashhal"),
    (rf"\bslave \([{A}]Abū\)", "slave (ʿAbd)"), (rf"\bSalamah ibn [{A}]Abū (?=ar-Raḥmān)", "Salamah ibn ʿAbd "), (r"\bZam's got\b", "Zamʿah got"),
    (rf"[{A}]Abū (?=ibn Jabr\b)", "Abū ʿAbs "), (rf"[{A}]Abū Hub-b\b", "Abū Ḥubāb"), (r"\bʿAbd Yaghutb\b", "ʿAbd Yaghūth"), (rf"\bAbū [{A}]Abū Allah\b", "Abū ʿAbdullāh"),
    (rf"\bNarrated [{A}]Ubayy ibn ʿUmar\b", "Narrated ʿUbayd ibn ʿUmayr"), (rf"\bNarrated [{A}]Urban\b", "Narrated ʿItbān"), (rf"\bNarrated [{A}]Abī ibn Ḥātim\b", "Narrated ʿAdī ibn Ḥātim"),
    (rf"\bʿAdb Allah\b", "ʿAbdullāh"), (rf"\b(on the authority of) [{A}]Aʿlā['’]", r"\1 al-ʿAlāʾ"), (rf"[{A}]Ata['’]al-", "ʿAṭāʾ al-"),
    (rf"\bal-[{A}]Alim (?=\(the All)", "al-ʿAlīm "), (rf"\bal-[{A}]Alim (?=\(the Kn)", "al-ʿĀlim "),
    (rf"\b([Aa]l-|[Aa]r-|[Aa]sh-)[{A}]+(?=(?:Aʿmash|Akwaʿ|Adab|Awzāʿī|Awsaṭ|Aylī|Aʿraj|Asadiyyah|Aṣamm|Ashʿar|Raḥmān|Shaʿbī|ʿ))", r"\1"),
    (rf"\b([Ii]bn|bin|bint|Abū|Narrated) [{A}](?=(?:Abū|Abī|Ubayy|Arqam|Mālik|Umāmah|Asmāʾ|Shuraḥbīl|Awfā|Bashīr|Usāmah|Sahl|Shuʿbah|Qurrah|Umm|ʿ)(?!\w))", r"\1 "),
    (rf"\b(bin|[Ii]bn|Abū) [{A}](?=ʿ\w|al-|Jubayr)", r"\1 "), (r"\bʿĀmīr\b", "ʿĀmir"), (r"\bal-ʿAʿlāʾ", "al-ʿAlāʾ"), (rf"(?<![\w{A}])[{A}]Arab\b", "Arab"),
    (r"\bBan[ūī] Abū Manāf\b", "Banū ʿAbd Manāf"), (rf"[{A}]Abū (?=al-Ḥamīd)|\bAbū (?=al-Muṭṭalib|ar-Raḥmān (?:al-Aʿraj|ibn Yazīd))", "ʿAbd "), (r"\bAbū al-Qays(?=, came)", "Abū al-Quʿays"),
    (r"\bʿUrwah-bin ", "ʿUrwah ibn "), (r"\bbin ·(?=ʿ)", "ibn "), (r"\bbin al khaṭṭāb\b", "ibn al-Khaṭṭāb"), (r"\bKhuzaymah bin habit\b", "Khuzaymah ibn Thābit"),
    (r"\bRifāʿah bin aid\b", "Rifāʿah ibn Zayd"), (r"\bRafa'a ibn Raft'(?= ibn Khad)", "Rifāʿah ibn Rāfiʿ"), (r"\bIsma'li\b", "Ismāʿīl"), (r"\bSalamah ibn Awka['’]", "Salamah ibn al-Akwaʿ"),
    (r"\bʿAbd Ayydb\b", "Abū Ayyūb"), (r"\bUmm Hishām hint\b", "Umm Hishām bint"), (r"\bthen Maʿādh\b", "then Muʿādh"), (r"\bYaya ibn\b", "Yaḥyā ibn"), (r"\bḤamzat\b", "Ḥamzah"),
    (r"\bKhabbāba\b", "Khabbāb"), (r"\bMaqal refused\b", "Maʿqil refused"), (r"\bBushr ibn Saʿīd\b", "Busr ibn Saʿīd"), (r"\bSalid ibn\b", "Saʿīd ibn"),
    (r"\bIbrahm an-", "Ibrāhīm an-"), (r"\bTallah ibn\b", "Ṭalḥah ibn"), (r"\bZiad ibn Aslam\b", "Zayd ibn Aslam"), (r"\bbin (?=(?:khaṭṭāb|malik|miʿyar|khadīj|saʿīd|ṣūḥān|sulaymān|sulaym|yasār|shuʿayb|shuʿbah)\b)", "ibn "),
    *((rf"\b(ibn) {name}\b", rf"\1 {'al-' * (name == 'khaṭṭāb')}{name.replace('malik', 'mālik').capitalize()}") for name in
      'khaṭṭāb malik miʿyar khadīj saʿīd ṣūḥān sulaymān sulaym yasār shuʿayb shuʿbah'.split()),
)]


def stray(table):
    """The name behind the apostrophe, with the closing one that stood for the hamzah: "al-'Adda' ibn Khālid"."""
    def put(m):
        g = m.groupdict()
        end = g.get('e') or ''
        return (g.get('b') or '') + table[g['w']] + ('' if end and table[g['w']][-1] == 'ʾ' else end)
    return put


def father(m):
    prev = before(m).strip('("“[\'‘').lower()
    owned = prev in OWNS
    if m['v'] == 'ū':
        return 'Abī' if prev in ('ibn', 'bint') else None
    return None if owned else 'Abū'


def spelled(arabic, text, log=None, table=None):
    """The text with one spelling of every name, and `Text` for where its words went."""
    t = Text(text)
    if not text:
        return t
    table = MARKS.index(arabic) if table is None else table
    for _ in range(4):
        before_ = t.now
        once(arabic, t, log, table)
        if t.now == before_:
            break                                              # a name that came apart gets its marks the next time round
    blessed(t)
    return t


# Slips of the press and of the scan that left a capital, or two words, inside a word: "Abū BAkr", "aI-Marwah", "GlorioUS",
# "reportedAllah's" (Abu, 2026-12-25: "check all random capitals in the middle of the word throughout the whole app").
# Found by Scripts/qa/inner_capitals.py, read by hand, each name beside the Arabic of its own hadith.
SLIPS = dict(line.strip().split(' > ') for line in """
    AllahuAkbar > Allāhu Akbar
    HIshām > Hishām
    BAkr > Bakr
    HAthman > Ḥathmah
    (xI.60) > (xl. 60)
    (XiV. 48) > (xiv. 48)
    bProphet > Prophet
    KAthīr > Kathīr
    THis > This
    THat > That
    THere > There
    WHen > When
    WHat > What
    MEssenger > Messenger
    Ash’ arIs > Ashʿarīs
    AllSah > Allah
    atTa'i > aṭ-Ṭāʾī
    athThaqafi > ath-Thaqafī
    magniÍy > magnify
    illAllāh > illallāh
    illaAllah > illallāh
    waLahu-l-ḥamd > wa-lahu-l-ḥamd
    Ḥajj-atTamattu > Ḥajj at-Tamattuʿ
    huwa-lHaiy-ul-Qayyūm > huwa-l-Ḥayyu-l-Qayyūm
    Saʿd-AsSahba > Sadd aṣ-Ṣahbāʾ
    MahmiJd > Maḥmūd
    aTayyaboh > Ṭaybah
    IsraiI > Isrāʾīl
    Isra'iI > Isrāʾīl
    AsSalamu-ʿAlayka > as-Salāmu ʿalayka
    AsSalam > as-Salām
    lakaI-ḥamdu > laka-l-ḥamdu
    lahuI-ḥamd > lahu-l-ḥamd
    antalGhafur-Raḥīm > anta-l-Ghafūru-r-Raḥīm
    antalGhafurur-Raḥīm > anta-l-Ghafūru-r-Raḥīm
    minAl-mutaṭahhirīna > mina-l-mutaṭahhirīna
    (saW) > (ﷺ)
    (sawS) > (ﷺ)
    (sallAllahu ʿAlayhi wa sallam) > (ﷺ)
    QurAn > Quran
    QUran > Quran
    narratedThat > narrated that
    bIamed > blamed
    al-MashAAar > al-Mashʿar
    WiIl > Will
    SubhanAllah > Subḥān Allah
    SubhanakAllahumma > Subḥānaka Allāhumma
    SubhānakAllahumma > Subḥānaka Allāhumma
    YarḥamukAllāh > Yarḥamukallāh
    raḥmatAllāhi > raḥmatullāhi
    hisfatherfromAliibnAbiTalibthattheMessengerof > his father from ʿAlī ibn Abī Ṭālib that the Messenger of
    suraYusuf > Sūrah Yūsuf
    IVly > My
    Dhu'shShamalayn > Dhu'sh-Shimālayn
    ByAllah > By Allah
    soUmar > so ʿUmar
    twoYamani > two Yamani
    askingYou > asking You
    HisWay > His Way
    ourProphet > our Prophet
    caH > call
    the additionI stood > the addition: I stood
    reportedThe > reported: The
    tHe would > He would
    tLe > the
    SayAmin > Say Āmīn
    groupS > groups
    mMajestic > Majestic
    aI-Marwah > al-Marwah
    AUbs > Allah's
    AHah's > Allah's
    AUah's > Allah's
    AbduUah > ʿAbdullāh
    Allah'sApostle > Allah's Apostle
    preIslamic > pre-Islamic
    BanU > Banū
    GlorioUS > Glorious
    In shaAllah > In sha Allah
    AbCi > Abū
    LMessenger > Messenger
    MesseDger > Messenger
    oLi > on
    reportedAllah's > reported Allah's
    MaIik > Mālik
    himHis > him His
    HellFire > Hell-Fire
    MAsjid > Masjid
    At-tahiyaatut-tayyibatus-salawatuLillah > At-taḥiyyātu-ṭ-ṭayyibātu-ṣ-ṣalawātu-lillāh
    alaMuhammad > ʿalā Muḥammad
    GLorify > Glorify
    narratorsP: Ibn Bazi'said: > narrators) Ibn Bazīʿ said:
    saidA > said
    HIad > Hady
    YHouse > House
    HOuse > House
    JamratualAqabah > Jamrat al-ʿAqabah
    BanūA-Muṭṭalib > Banū al-Muṭṭalib
    thatAl; -Barāʾ bnin > that al-Barāʾ ibn
    aMusinnah > a Musinnah
    al-aKhudrī > al-Khudrī
    SAahi > Sahl
    Sahi ibn Abī Ḥathmah > Sahl ibn Abī Ḥathmah
    MayAllah > May Allah
    MatAllah > May Allah
    wouId > would
    BilaI > Bilāl
    SuIaim > Sulaym
    bIood > blood
    calIed > called
    sIept > slept
    ʿAlasalat, Ḥayya ʿAlalFalah > ʿalaṣ-ṣalāh, Ḥayya ʿalal-falāḥ
    SAhl > Sahl
    SUnnah > Sunnah
    AthThawri > ath-Thawrī
    ALlah > Allah
    SSubḥān > Subḥān
    Lailaha ilIa Huwa > Lā ilāha illā Huwa
    IsrAel > Israel
    (Iqa ma as-SaIãt) > (Iqāmat aṣ-Ṣalāt)
    Sami'aAllahu > Samiʿa Allāhu
    aFter > After
    DATes > Dates
    FRom > From
    GIves > Gives
    LifeLong > Life-Long
    RIng > Ring
    LIked > Liked
    FIght > Fight
    What Has ibn Related > What Has Been Related
    What Has Ben Related > What Has Been Related
    (ﷺ) saws > (ﷺ)
    'alaMuhammad > ʿalā Muḥammad
    (ﷺ)s > (ﷺ)
    lifetome > lifetime
    help.'Allahsays > help.' Allah says
    Asʾalu Allahal-jannah > Asʾalu-llāha-l-jannah
    Asʾal Allahal-jannah wa author billahi > Asʾalu-llāha-l-jannah wa aʿūdhu billāhi
    A'sal Allahal-jannah > Asʾalu-llāha-l-jannah
    ilāha ill Allah > ilāha illallāh
    Daral-Qaḍāʾ > Dār al-Qaḍāʾ
    wheatever > whatever
    calamityafflicted > calamity-afflicted
    goodsmelling > good-smelling
    twentyseventh > twenty-seventh
    onefifth > one-fifth
    Malikthat > Mālik that
    be pon him > be upon him
    (ﷺ)m > (ﷺ)
    ﷺsay: > ﷺ say:
    Allahﷺ doing > Allah ﷺ doing
    (SAW0 > (ﷺ)
    (saw0 > (ﷺ)
    9saw) > (ﷺ)
    (ﷺ0 > (ﷺ)
    (peace be upon him0 > (peace be upon him)
    the Prophet saws > the Prophet (ﷺ)
    (the Prophet SAW) > (the Prophet ﷺ)
    be sacrifice(i for you > be sacrificed for you
    (man)had > (man) had
    (ra)said > (ra) said
    (Ṣaḥīḥ)ʿAbdullāh > (Ṣaḥīḥ) ʿAbdullāh
    no need of it.“The > no need of it.” The
    come to us?‘Say > come to us?’ Say
    I am jibrīl.“I said > I am Jibrīl.” I said
    do you say?“He > do you say?” He
    in charity."The Prophet > in charity." The Prophet
    of Allah (SWT)?“Then > of Allah (SWT)?” Then
    a hypocrite."He > a hypocrite." He
    except You)."Another > except You)." Another
    pleased with it."He > pleased with it." He
    into Paradise."So > into Paradise." So
    wrong doers."He > wrong doers." He
    al-i-ʿImrān > Āl ʿImrān
    al-i-'lmran > Āl ʿImrān
    al-i-Muḥammadin > Āli Muḥammadin
    Abū i Bakr > Abū Bakr
    Abū i Hurayrah > Abū Hurayrah
    Al14 Aṣfar > al-Aṣfar
    Al56 Ḥantam > al-Ḥantam
    An35 Najwā > an-Najwā
    Ar64 Raḥmān > ar-Raḥmān
    date108 palms > date palms
    Tha'1abah > Thaʿlabah
    1shaq > Isḥāq
    ahout > about
    A1-Hakim > al-Ḥakam
    A1-Ḥajj > al-Ḥajj
    A1-Jumaḥī > al-Jumaḥī
    Ah1 > Ahl
    O Arab1 > O Arab!
    ʿAlī4, > ʿAlī;
    an-Nisāʾ4 > an-Nisāʾ 4
    at-Tawbah9 > at-Tawbah 9
    Sūrah16 > Sūrah 16
    Sūrah3 > Sūrah 3
    Sūrah4āyāt > Sūrah 4 āyāt
    Sūrah58 > Sūrah 58
    Sūrah84 > Sūrah 84
    Sūrah l0 > Sūrah 10
    āyāt l76 > āyāt 176
    al-lnshiqaq > al-Inshiqāq
    no. 1I8 > no. 118
    No. 10S9 > No. 1059
    iii, S57 > iii, 557
    slave 9asdiyah) > slave (as diyah)
    9in prayer > in prayer
    9or the relatives) > (or the relatives)
    9the game) > (the game)
    she-camels0 > she-camels)
    [Wipe1 the hair > [Wipe] the hair
    Messe4nger > Messenger
    Yu8saf > Yūsuf
    anothe4r > another
    believe4r > believer
    bu8t > but
    bī8n Ma di Karib > ibn Maʿdī Karib
    Abū lyas > Abū Iyās
    Abū akr > Abū Bakr
    Abū put his > Abū Ayyūb put his
    Abū ibn Zamʿah > ʿAbd ibn Zamʿah
    Banū ibn Qurayẓah > Banū Qurayẓah
    'Abī ibn al-Mubārak > ʿAlī ibn al-Mubārak
    'Abī ibn ʿArafāt > ʿAdī ibn Arṭāh
    di8d > did
    m3e > me
    no9t > not
    not6 > not
    spoi1s > spoils
    suff8ice > suffice
    th4em > them
    wif3e > wife
    Advise u5 > Advise us
    Ile said > He said
    cannot see Ilim > cannot see Him
    lf the people > If the people
    lf any > If any
    hirn > him
    Hirn > Him
    Haditb > Hadith
    wornan > woman
    ls he > Is he
    Banī-lsrael > Banī Isrāʾīl
    ln case > In case
    lt is > It is
    rnarried > married
    Ia jalaba > Lā jalaba
    tliree tinies > three times
    clotb > cloth
    waslied > washed
    witli > with
    polytlieist > polytheist
    Prophet clining > Prophet doing
    clug to it > clung to it
    Iying > lying
    a Iie > a lie
    "Ias you > "I ask you
    (ﷺ) .1 intended > (ﷺ). I intended
    ' l f you > ' If you
    Tel l me > Tell me
    (رضي الله عنه)l from > (رضي الله عنه) from
    Al-Awza’l > Al-Awzāʿī
    Nās&’l > Nasāʾī
    at-Ta'l > aṭ-Ṭāʾī
    Dbu'l Hjjja > Dhu'l-Ḥijjah
    ibn Wai'l > ibn Wāʾil
    and i becomes > and it becomes
    should 1 do? > should I do?
    Muḥrim. 1 then > Muḥrim. I then
    skin light.1 > skin light.
    the outcast.1 > the outcast.
    of Allah.3 O Allah > of Allah. O Allah
    Your mercy.4 > Your mercy.
    my religion.1 > my religion.
    after it.2 My Lord > after it. My Lord
    of the grave.3 > of the grave.
    this day,2 > this day,
    Your Name1 > Your Name
    righteous slaves.2 > righteous slaves.
    O Allah,1 > O Allah,
    Your slaves.2 > Your slaves.
    the Injīl1 > the Injīl
    the forelock.2 > the forelock.
    (three times).1 > (three times).
    (three times).2 > (three times).
    to anyone.3 > to anyone.
    other side.4 > other side.
    be rewarded.1 > be rewarded.
    your departed.2 > your departed.
""".strip().splitlines())
SLIP = re.compile(rf"(?<![{L}ʿʾ])(?:{'|'.join(map(re.escape, sorted(SLIPS, key=len, reverse=True)))})(?![{L}ʿʾ])")
# Letters and signs that came loose from their word, or landed inside a sentence that is not theirs: "raised h is head", "Allah'&
# Messenger", "The!y said", 'said:"The'. Same source as SLIPS, each one read in its sentence and, for a name, beside the Arabic.
LOOSE = dict(line.strip().split(' => ') for line in """
    Ibrāhīm LiI stood => Ibrāhīm (Abraham) stood
    A.s-Ṣalawāt (the prayers) => aṣ-Ṣalawāt (the prayers)
    middle SaM! (i.e. => middle Ṣalāt (i.e.
    Prohi8bition => Prohibition
    the small Hadith by ablution => the small Ḥadath by ablution
    the big Hadith by taking => the big Ḥadath by taking
    filled with puss => filled with pus
    insides with puss => insides with pus
    the puss or sweat => the pus or sweat
    say:,Hsten with => say: "Hasten with
    LaʿAmrullahi (By => La-ʿamru-llāhi (By
    nasaraʿAbdahu wa hazama => naṣara ʿabdahu wa hazama
    ibn Saʿd As'Saidi => ibn Saʿd as-Sāʿidī
    Sam'Alaika (death => Sām ʿalayka (death
    or'Sabbih isma Rabbi ka-l-Aʿlā => or 'Sabbiḥ isma Rabbika-l-Aʿlā
    of their DuʿĀʾ for him.” => of their duʿāʾ for him).”
    Dāwūd and An’Nasa’i] => Dāwūd and an-Nasāʾī]
    “La'Ilaha illall-ah.” => “Lā ilāha illa-llāh.”
    Sami'Allahu liman ḥamidah => Samiʿ Allāhu liman ḥamidah
    Ma sha'Allah. Wa => Mā shāʾ Allāh. Wa
    plural‘Arafat are => plural ʿArafāt are
    Jābir ibn ʿAbdullāh alʾAnṣārī => Jābir ibn ʿAbdullāh al-Anṣārī
    for whichʿAbdullāh => for which ʿAbdullāh
    On thisʿAbdullāh => On this ʿAbdullāh
    WhenʿUmar => When ʿUmar
    'A'Asha (Allah => ʿĀʾishah (Allah
    (Hadrat'Ali) => (Ḥaḍrat ʿAlī)
    out on'Id-ul-Fiṭr => out on ʿĪd al-Fiṭr
    your ti'Ith => your tilth
    Saʿīd Al'Khudrī => Saʿīd al-Khudrī
    called Ar'Rayyan => called ar-Rayyān
    stoned Jamratul'Aqabah => stoned Jamrat al-ʿAqabah
    ibn AlʿAyzār => ibn al-ʿAyzār
    from AlʿIrbāḍ => from al-ʿIrbāḍ
    Hāshim ad-dastawāʾĪ => Hishām ad-Dastawāʾī
    Abū Saʿd al-KHudrī => Abū Saʿīd al-Khudrī
    THe tradition => The tradition
    ABū Saʿīd => Abū Saʿīd
    “OʿUmar => “O ʿUmar
    “oʿUmar => “O ʿUmar
    alʿAbbās and ʿAlī came => Al-ʿAbbās and ʿAlī came
    When alʿAbbās came => When al-ʿAbbās came
    He sumar waited => He [ʿUmar] waited
    IIe said => He said
    HRe who => He who
    XOIt was => It was
    ‘Idul Ad-ha) => ʿĪd al-Aḍḥā)
    some hari a. [A dish => some harīsah. [A dish
    the partince, of ways => the parting of ways
    Wher. the Companions => When the Companions
    hangin. over it => hanging over it
    me durin. the night => me during the night
    havin. regained => having regained
    in thic. expedition => in this expedition
    (ﷺ) as sayin.: => (ﷺ) as saying:
    Qatādah saia. that => Qatādah said that
    havinc, pictures => having pictures
    says: 'A meen! => says: 'Āmīn!
    (ﷺ) qaid: => (ﷺ) said:
    he (, Ammir) => he (ʿAmmār)
    with us is that aman recites => with us is that a man recites
    make it for bidden to => make it forbidden to
    ḥamda wan-ni; mata laka => ḥamda wan-niʿmata laka
    fo rhim whether => for him whether
    as peedy answer => a speedy answer
    ṣarf wald ʿadl => ṣarf wa lā ʿadl
    ston ground => stony ground
    safarinā hadh al-birra => safarinā hādhā al-birra
    wa ash hadu anna => wa ashhadu anna
    consider dultery => consider adultery
    alʿalim => al-ʿālim
    we arte from it and we made some if it => we ate from it and we made some of it
    let him not utte obscene a fast, let him not utter => let him not utter
    sell me you alve for => sell me your slave for
    Cf. Al-Qur an; => Cf. Al-Quran;
    prayer of every thing and by => prayer of everything and by
    good for me in every thing => good for me in everything
    used to start every thing from => used to start everything from
    Do every thing else => Do everything else
    has power over every thing. => has power over everything.
    ʿAqabah every thing but => ʿAqabah everything but
    Allah created every thing, => Allah created everything,
    appears at every thing done => appears at everything done
    best informed about every thing => best informed about everything
    for every body will => for everybody will
    Every body is given => Everybody is given
    worship any thing => worship anything
    Is there any thing => Is there anything
    "Is there any thing => "Is there anything
    there is any thing for => there is anything for
    never forgot any thing => never forgot anything
    not do any thing => not do anything
    narrating any thing => narrating anything
    swear by any thing => swear by anything
    give for any thing => give for anything
    did not see any body => did not see anybody
    tell me some thing => tell me something
    look for some thing => look for something
    to do some thing => to do something
    increase some thing of => increase something of
    Some body said => Somebody said
    Eat what ever is => Eat whatever is
    believed in what ever => believed in whatever
    us with what ever => us with whatever
    (for him) what ever => (for him) whatever
    Take what ever => Take whatever
    and what ever Allah => and whatever Allah
    "What ever Allah => "Whatever Allah
    and who ever has => and whoever has
    and who ever wished => and whoever wished
    And who ever seeks => And whoever seeks
    "Who ever => "Whoever
    and when ever he => and whenever he
    that when ever he => that whenever he
    When ever Allah => Whenever Allah
    that which ever group => that whichever group
    which ever of them => whichever of them
    with whom ever he => with whomever he
    So where ever you => So wherever you
    Iḥrām any where on => Iḥrām anywhere on
    find no where to => find nowhere to
    him where upon the => him whereupon the
    wolf, where upon the => wolf, whereupon the
    an-Naḍīr, where upon he => an-Naḍīr, whereupon he
    (9.34) where upon => (9.34) whereupon
    fever where upon he => fever whereupon he
    prayers where upon he => prayers whereupon he
    that, where upon he => that, whereupon he
    for an other year => for another year
    (In an other narration => (In another narration
    by an other Verse => by another Verse
    whereupon an other man => whereupon another man
    “He is a sleep” => “He is asleep”
    vowel a (with out doubling => vowel a (without doubling
    his, with out the => his, without the
    ourselves with out right => ourselves with our right
    them with out whips => them with our whips
    told th at they => told that they
    says th at “is => says that “is
    told th at he => told that he
    told th at when => told that when
    girl th at it => girl that it
    result th at it => result that it
    replied th at th at was => replied that that was
    told th at once => told that once
    had stood, a nd he => had stood, and he
    greeting, a nd I => greeting, and I
    which o f them => which of them
    Garden an d whatever => Garden and whatever
    got him self cupped => got himself cupped
    He did for give also => He did forgive also
    would be for given => would be forgiven
    before mid day. => before midday.
    him be cause of => him because of
    (ﷺ) there upon said => (ﷺ) thereupon said
    prostrated them selves => prostrated themselves
    hadith th is the same => hadith is the same
    wretchedness over came us => wretchedness overcame us
    good; will there by any evil => good; will there be any evil
    "Will there by any evil => "Will there be any evil
    for people to day to you => for people to say to you
    Allah 's => Allah's
    of the Qur an, so => of the Quran, so
    be- comes => becomes
    some- one => someone
    every- thing => everything
    Some- times => Sometimes
    Re- member => Remember
    your- self => yourself
    sun- shine => sunshine
    where- upon => whereupon
    dis- couraged => discouraged
    circumambu- lates => circumambulates
    with- out => without
    pre- ordained => preordained
    be- came => became
    contemplat- ing => contemplating
    there- upon => thereupon
    There- upon => Thereupon
    un- mindful => unmindful
    for- givest => forgivest
    eye- sight => eyesight
    water- melons => watermelons
    up- standingness => upstandingness
    with-out => without
    some-thing => something
    there-in => therein
    Here-after => Hereafter
    an-other => another
    pro-longed => prolonged
    like-wise => likewise
    who-ever => whoever
    Who-ever => Whoever
    When-ever => Whenever
    after-wards => afterwards
    After-wards => Afterwards
    our-selves => ourselves
    dis-liked => disliked
    im-prisoned => imprisoned
    pro-duce => produce
    inter-course => intercourse
    any-thing => anything
    some-one => someone
    any-one => anyone
    No-body => Nobody
    with-holds => withholds
    house-hold => household
    fore-heads => foreheads
    over-whelming => overwhelming
    dis-obedience => disobedience
    There-upon => Thereupon
    hard-ship => hardship
    kin-ship => kinship
    con-tributes => contributes
    men-struous => menstruous
    trust-worthy => trustworthy
    praise-worthy => praiseworthy
    Praise-worthy => Praiseworthy
    off-spring => offspring
    for-ever => forever
    Prophet-hood => Prophethood
    Messenger-ship => Messengership
    yester-night => yesternight
    co-habits => cohabits
    two- third => two-third
    thirty- five => thirty-five
    minad- danas => minad-danas
    tabarakas- muka => tabarakas-muka
    thirty- three => thirty-three
    non- obligatory => non-obligatory
    fair- skinned => fair-skinned
    date- palm => date-palm
    waist- wrap => waist-wrap
    one- sixth => one-sixth
    slow- moving => slow-moving
    thorn- prick => thorn-prick
    harrin- nar => harrin-nar
    milch- camel => milch-camel
    Hell- fire => Hell-fire
    head- covering => head-covering
    sleeping- place => sleeping-place
    twenty- three => twenty-three
    non- believers => non-believers
    night- time => night-time
    she- camel => she-camel
    chick- peas => chick-peas
    thirty- first => thirty-first
    twenty- first => twenty-first
    game- meat => game-meat
    all- inclusive => all-inclusive
    well- watered => well-watered
    half- siblings => half-siblings
    half- brother => half-brother
    full- brother => full-brother
    bride- price => bride-price
    re- marry => re-marry
    slave- girl => slave-girl
    such- like => such-like
    slave- girls => slave-girls
    drinking- vessel => drinking-vessel
    one- third => one-third
    re- sell => re-sell
    share- cropping => share-cropping
    Share- cropping => Share-cropping
    Pre- emption => Pre-emption
    pre- emption => pre-emption
    tooth- stick => tooth-stick
    agreed- on => agreed-on
    blood- money => blood-money
    water- skins => water-skins
    two- thirds => two-thirds
    blood- relatives => blood-relatives
    sixty- nine => sixty-nine
    full- grown => full-grown
    as- sunnah => as-sunnah
    boon- companions => boon-companions
    she- camels => she-camels
    riding- beast => riding-beast
    life- tenancy => life-tenancy
    blood- relationship => blood-relationship
    wedding- feast => wedding-feast
    signet- ring => signet-ring
    forty- sixth => forty-sixth
    well- built => well-built
    one- half => one-half
    twenty- seven => twenty-seven
    twenty- ninth => twenty-ninth
    thirst- quenching => thirst-quenching
    blood- relation => blood-relation
    desert- dweller => desert-dweller
    And he- said: => And he said:
    crazy - or insane- one => crazy - or insane - one
    a speech- on one => a speech on one
    suchand- such a place => such-and-such a place
    brotherin- law => brother-in-law
    nephew is- ill => nephew is ill
    right to- be => right to be
    and Al- hakim => and al-Ḥākim
    openly- had => openly had
    Allah ta- ala => Allah taʿālā
    conquered and- people => conquered and people
    from the- tribe => from the tribe
    observin- his prayer => observing his prayer
    (permit- fed) => (permitted)
    of trans- witters => of transmitters
    no- one could => no one could
    No- one must => No one must
    a mid day nap => a midday nap
    (my short comings) => (my shortcomings)
    worship ping => worshipping
    (ﷺ) al lowed => (ﷺ) allowed
    his lab our => his labour
    who pre pares => who prepares
    has remind ed => has reminded
    be pro longed => be prolonged
    those who se righteousness => those whose righteousness
    he ads one hundred => he adds one hundred
    the in jury => the injury
    must not dem and => must not demand
    as say ing => as saying
    of Allah enter ed => of Allah entered
    your places. 1 have stayed => your places. I have stayed
    of My Mercy. 1 shall => of My Mercy. I shall
    soand- so => so-and-so
    of such and- such star => of such-and-such star
    so-and so => so-and-so
    so and-so => so-and-so
    such and-such => such-and-such
    such-and such => such-and-such
    and that on such- and – such a day => and that on such-and-such a day
    that verify I have- made => that verily I have made
    said: 15 there any- thing out => said: Is there anything out
    decides to create any- thing => decides to create anything
    was permitted in- the early => was permitted in the early
    keep His foot there- in => keep His foot therein
    liyal- khayra => liyal-khayra
    fitnatal- qabri => fitnatal-qabri
    fil- ahli => fil-ahli
    wal- mal => wal-mal
    lahul- mulku => lahul-mulku
    oft- repeated => oft-repeated
    date- fruits => date-fruits
    date- fruit => date-fruit
    date- stones => date-stones
    wal- bukhl => wal-bukhl
    Ash- hadu => Ashhadu
    minal- kasali => minal-kasali
    wal- kasali => wal-kasali
    bil- jannati => bil-jannati
    self- esteem => self-esteem
    Rabb- ighfir => Rabb-ighfir
    self- sufficiency => self-sufficiency
    tender- hearted => tender-hearted
    barley- bread => barley-bread
    red- beaked => red-beaked
    ill- natured => ill-natured
    palm- tree => palm-tree
    mild- mannered => mild-mannered
    water- skin => water-skin
    said: Al- waghrah => said: Al-waghrah
    all equal- in Diyah· ten => all equal in Diyah: ten
    I heard Muas- ibn Salamah-say => I heard Mūsā ibn Salamah say
    kept a dog ther than => kept a dog other than
    (ther is no need => (there is no need
    loves anda kind => loves and a kind
    The word comet from a root => The word comes from a root
    ad-Da‘ awat al-kabīr => ad-Daʿawāt al-kabīr
    knew batter than them => knew better than them
    know beet. One => know best. One
    about boot yand do => about booty and do
    I shall brine, a witness => I shall bring a witness
    no one cane withhold => no one can withhold
    (to clarity) => (to clarify)
    asked about dated which => asked about dates which
    who dons not hate => who does not hate
    buy fates for a dirham => buy dates for a dirham
    one who foes out to => one who goes out to
    sent him hats in => sent him dates in
    what haven and earth => what heaven and earth
    I haven been prohibited => I have been prohibited
    towards the heave. => towards the heaven.
    no orphan hood after => no orphanhood after
    said to the inter Peter => said to the interpreter
    their kins men => their kinsmen
    (the ling of the => (the link of the
    there is ling Qunūt => there is long Qunūt
    Com- mader of Faithful => Commander of the Faithful
    makes the mall mudabbar => makes the man mudabbar
    a mans aid, => a man said,
    (in this matte Later => (in this matter). Later
    of punish ment) => of punishment)
    did not ofer gthe => did not offer the
    after paving maintenance => after paying maintenance
    may peach be upon => may peace be upon
    sandy plane which => sandy plain which
    me, mar rating from => me, narrating from
    the categ ries => the categories
    When prices roses, => When prices rose,
    Prophet saas used => Prophet (ﷺ) used
    of Allah (saws, (and) => of Allah (ﷺ), (and)
    the sane statement => the same statement
    said sant is death => said sam is death
    feel sate from => feel safe from
    enable the sate of => enable the sale of
    Rather slam] the => Rather [I am] the
    to I slam. => to Islam.
    We stoop up in => We stood up in
    a man stoop up => a man stood up
    back swill be => backs will be
    my follower swill remain => my followers will remain
    upraise be to => praise be to
    Rhyming vase like the vase of => Rhyming verse like the verse of
    on the wrap or the weft => on the warp or the weft
    a funeral whet it => a funeral when it
    after whey were => after they were
    and whey were => and they were
    whils tthose who => whilst those who
    mention of whit Ibn => mention of what Ibn
    iḥrām to doumra => iḥrām to do ʿumrah
    mā alamtu minhā => mā ʿalimtu minhā
    ibn Mahk, and a daughter => ibn Mālik, and a daughter
    Yūsuf ibn Mahk => Yūsuf ibn Māhak
    Masjid Harim => al-Masjid al-Ḥarām
    Lahl Jamal => Laḥy Jamal
    with a Muhram => with a Maḥram
    Radd as-Saldm => Radd as-Salām
    (Bukhar! and Muslim => (Bukhārī and Muslim
    ‘Umamir => ʿUwaymir
    ‘Uwaimr => ʿUwaymir
    ‘lkrimah => ʿIkrimah
    (liadrat 'All) => (Ḥaḍrat ʿAlī)
    when he ldesirer of Paradise) sai Thou mocking => when he (the desirer of Paradise) said: Art Thou mocking
    stalping our things => slapping our thighs
    slave shouted be given => slave should be given
    b.rryirg children => burying children
    sacr ficed => sacrificed
    categ ries => categories
    i ncrease => increase
    in the ouse) => in the house)
    Resurrec tion => Resurrection
    applica- tion => application
    been men. tioned => been mentioned
    transmit ters => transmitters
    the a tliority => the authority
    sub- stantiated => substantiated
    trans - mitted => transmitted
    hold- ing => holding
    mentruat- ing => menstruating
    regard - ing => regarding
    circumambl" te => circumambulate
    Abū Tha labah => Abū Thaʿlabah
    Abū Hu raira => Abū Hurayrah
    pre-lslamic => pre-Islamic
    was m Iʿtikāf => was in Iʿtikāf
    H is Apostle => His Apostle
    (ﷺ) s or seen => (ﷺ) or seen
    the s of (date) => the sale of (date)
    (ﷺ) c had been => (ﷺ) had been
    have o concern => have no concern
    share o a jointly => share of a jointly
    company o; the => company of the
    The!y said => They said
    raised h is head => raised his head
    welcomed o son => welcomed O son
    and t was only => and it was only
    example o the => example of the
    By H him Who => By Him Who
    legs n the well => legs in the well
    ibn N i 'man => ibn an-Nuʿmān
    Pledge o allegiance => Pledge of allegiance
    to h s marriage => to his marriage
    that he e called => that he be called
    anything m order => anything in order
    call it t, y a name => call it by a name
    Prophet (ﷺ) s said => Prophet (ﷺ) said
    born m the => born in the
    night m order => night in order
    afraid o Allah => afraid of Allah
    person than l? => person than I?
    chop off h is neck => chop off his neck
    men of u understanding => men of understanding
    Ubayy b n Kaʿb => Ubayy ibn Kaʿb
    made you o what => made you do what
    other than h is father => other than his father
    some e others => some others
    the f ire => the fire
    share of h is wife => share of his wife
    (ﷺ) L at home => (ﷺ) at home
    (I n the dream) => (In the dream)
    you d better => you'd better
    two day s too => two days too
    when I m sexually => when I am sexually
    beatin g of => beating of
    Will we g out => Will we go out
    Sa; b ibn Jaththāmah => Ṣaʿb ibn Jaththāmah
    Assam o ʿalayka => As-sāmu ʿalayka
    thei r mounts => their mounts
    f rom => from
    all u p and => all up and
    of grai n or => of grain or
    grain o rseed => grain or seed
    would b be => would be
    al-Khatt&b => al-Khaṭṭāb
    iqāmah s without => iqāmahs without
    emancipation j of => emancipation of
    reasonable b manner => reasonable manner
    services, i | both => services, both
    her t husband => her husband
    the Lord, t or => the Lord, or
    the m atter => the matter
    him m what => him in what
    season it t It => season it? It
    a t God's => at God's
    a t their => at their
    a t night => at night
    was s mile => was a mile
    ta t => that
    w,) uld be => would be
    (Allah o Akbar =Allah => (Allāhu Akbar = Allah
    sometirres => sometimes
    transmitted by Abū Uwana => transmitted by Abū ʿAwānah
    narrated o the authority => narrated on the authority
    would o to the => would go to the
    W hen => When
    (ﷺ) u saying => (ﷺ) as saying
    dearer o them => dearer to them
    said: o brother => said: O brother
    went t o ʿArafāt => went to ʿArafāt
    and i. e shaved it => and he shaved it
    Id y companion => My companion
    them to y, our => them to your
    chains o transmitters => chains of transmitters
    start t mall => start a small
    entere d => entered
    (may p,. ace be upon him) => (may peace be upon him)
    peace be u n him => peace be upon him
    (tinny peace be upon him) => (may peace be upon him)
    torment y as long => torment as long
    water-skin's,. dried => water-skin's dried
    Mess-., nger => Messenger
    the lette., (sent => the letter (sent
    conceive of ab., ug doubtful => conceive of anything doubtful
    he die, & as a martyr => he dies as a martyr
    and a night. =" It => and a night. It
    make one'& brother => make one's brother
    k f. r. => k. f. r.
    You d not => You did not
    (SWT)r relieves => (SWT) relieves
    people f Uḥud => people of Uḥud
    ten o a camel => ten on a camel
    Qiyām n Ramaḍān => Qiyām in Ramaḍān
    Ramaḍān n prayer => Ramaḍān in prayer
    may Allah e pleased => may Allah be pleased
    Hold on, o Qabīṣah => Hold on, O Qabīṣah
    other s did => others did
    said: b 'I saw => said: 'I saw
    pace)b in => pace) in
    So P picked => So I picked
    Whoever keep s dog => Whoever keeps a dog
    on e Qurat => one Qīrāṭ
    Yes, m unless => Yes, unless
    and o not cut => and do not cut
    came out to s and => came out to us and
    in the case f 'Aray => in the case of ʿArāyā
    in the case o 'Ayaya => in the case of ʿArāyā
    Azid ibn Thābit => Zayd ibn Thābit
    amount f dried => amount of dried
    Ṣāʿ s => Ṣāʿs
    for s Ṣāʿ => for a Ṣāʿ
    d o not => do not
    there w a man => there was a man
    place, b before => place, before
    went o Khaybar => went to Khaybar
    The n can => Then can
    should e given => should be given
    al-Muhgirah b in Shu'bad => al-Mughīrah ibn Shuʿbah
    ʿĀqilah h of => ʿĀqilah of
    you b brought => you brought
    punishment b becomes => punishment becomes
    then h esaid => then he said
    went out t them => went out to them
    with her)u reported => with her) reported
    and Muslim].n => and Muslim].
    The Prophet a(ﷺ) => The Prophet (ﷺ)
    ({ﷺ) => (ﷺ)
    with him((he is => with him) (he is
    it n your garment => it on your garment
    row s the Prophet => row so the Prophet
    turn you o a => turn you to a
    silently o audibly => silently or audibly
    said t myself => said to myself
    and t his right => and to his right
    (similar t Hadith => (similar to Hadith
    saw it n the => saw it on the
    the end f the => the end of the
    S he sent => So he sent
    grave, s he lined => grave, so he lined
    back t him => back to him
    worshippers o Allah => worshippers of Allah
    their f aces => their faces
    slaves t judge => slaves to judge
    for e=me => for me
    whoever is t be => whoever is to be
    transmitters. The chain of of => transmitters. The chain of
    has has said => he has said
    man who was on of of the => man who was on one of the
    when when of us => when one of us
    so why have have a bet => so why not have a bet
    narrated the the => narrated that the
    saying th is is a => saying this is a
    too I I went => too. I went
    it is is similar => it is similar
    the Messenger of Allah Allah => the Messenger of Allah
    stung you you have => stung you, you have
    fro Me. => from Me.
    prescribed for you you would => prescribed for you, you would
    ordered that you you?' => ordered that you do?'
    his head:; and => his head; and
    three time,:"Glory => three times: "Glory
    ransom.. Thus => ransom. Thus
    telling lies.. => telling lies.
    a festiva!. => a festival.
    lead the payer.;: => lead the prayer.'"
    of the merciful.;: => of the merciful.'"
    He said,;He has => He said, 'He has
    the truth, 'ʿUmar. => the truth, ʿUmar.
    He replied,:Yes, my son. => He replied, "Yes, my son.
    The Prophet;; said => The Prophet (ﷺ) said
    The Prophet;, said => The Prophet (ﷺ) said
    to the Prophet;, => to the Prophet (ﷺ),
    to the Prophet,, => to the Prophet (ﷺ)
    if He will,. He => if He will, He
    he said,. "Then => he said, "Then
    armies.,, fought => armies fought
    Sufyān said., "O => Sufyān said, "O
    fro,,, this land => from this land
    prayer?.. ʿAlī => prayer?" ʿAlī
    forgive him?. " (See => forgive him?" (See
    or silver .. ring => or silver ring
    Messenger of Allah'. .. as if => Messenger of Allah'... as if
    Messenger (ﷺ):, Saʿdayk!' => Messenger (ﷺ), Saʿdayk!"
    Mālik said,."I => Mālik said, "I
    (ﷺ) said,”Prize => (ﷺ) said, “Prize
    be to Allah,”for => be to Allah,” for
    al-Baydāʾ,. ʿUmar => al-Baydāʾ, ʿUmar
    rakʿahs ,. => rakʿahs,
    Nasāʾī,. Ibn Mājah => Nasāʾī, Ibn Mājah
    ibn Zayd,. ʿUthmān => ibn Zayd, ʿUthmān
    the hadith,. i. e. => the hadith, i.e.
    this addition;, I => this addition: I
    quoted the Quran., The => quoted the Quran: The
    in Rajab,; what => in Rajab; what
    disharmony among you.,Abū ʿAbd ar-Rabin => disharmony among you. Abū ʿAbd ar-Raḥmān
    prayed, tjem jāʾ addressed te,, (reciting => prayed, then he addressed them (reciting
    ordered Bilah to call => ordered Bilāl to call
    wear in Iḥrām.;; => wear in Iḥrām."
    "I sqa Ibn Masʿūd stone => "I saw Ibn Masʿūd stone
    then he said:;This => then he said: 'This
    other God-is the => other God - is the
    then eat.,' I said: 'Even it he => then eat.' I said: 'Even if he
    upset today., He => upset today." He
    ʿUmar.b.ʿAbd al-ʿAzīz => ʿUmar ibn ʿAbd al-ʿAzīz
    (And he said:)'Whoever => (And he said:) 'Whoever
    'Return to it.,' so => 'Return to it,' so
    or a stick,; He => or a stick.' He
    a picture,; the => a picture.' The
    we cooked the., Then => we cooked them. Then
    feed my family,. And the => feed my family and the
    my neighbors,; The => my neighbors.' The
    another sacrifice,; He => another sacrifice.' He
    keep an appointment,; The => keep an appointment.' The
    met me last night,; He => met me last night.' He
    to meet me last night,; He => to meet me last night.' He
    my household,; or => my household, or
    take the oath., So the excused => take the oath. So he excused
    He said: 'No., He => He said: 'No.' He
    said: "No,; should => said: "No; should
    let you retaliate., => let you retaliate.'
    He said: 'No., Minā => He said: 'No. Minā
    Prophet said:;He is => Prophet said: "He is
    a man from the Anṣār said: ‘”O => a man from the Anṣār said: “O
    I am ]unub => I am Junub
    bottom of it.”.He => bottom of it.” He
    replied: yes> The => replied: yes. The
    al=Aʿraj => al-Aʿraj
    (1 Ṣāʿ = Mudds) => (1 Ṣāʿ = 4 Mudds)
    (Suratas- Sajdah #32) => (Sūrat as-Sajdah #32)
    Sūrah-Ad-Dahr #76 => Sūrat ad-Dahr #76
    A Wasqs equals 60 Sa's) & (1 Sa=3 K gms App.) => A Wasq equals 60 Ṣāʿs) & (1 Ṣāʿ = 3 kg approx.)
    60 Sa's) and 1 Sa'= 3 kg. approximately => 60 Ṣāʿs and 1 Ṣāʿ = 3 kg approximately
    (ﷺ) &, and => (ﷺ) and
    even one = then => even one - then
    Tha~laba => Thaʿlabah
    113 &114 => 113 & 114
    camel load=60 => camel load = 60
    intercede for & large => intercede for a large
    and & called => and called
    "Ues." I said: "Where>" => "Yes." I said: "Where?"
    hand> and => hand, and
    Abū Al-=Ashʿath => Abū al-Ashʿath
    Al!ah => Allah
    !t was => It was
    3:33} => 3:33)
    [ʿUmar} => [ʿUmar]
    He (ʿUthmān] has => He (ʿUthmān) has
    (رضي الله عنه) Said. He => (رضي الله عنه) said: He
    |al-Anʿām 6.83) => (al-Anʿām 6:83)
    {i.e. its torments) => (i.e. its torments)
    {wuḍūʾ) => (wuḍūʾ)
    The Prophet () did => The Prophet (ﷺ) did
    to him (saying} => to him (saying)
    messenger of Allah ^ asked => messenger of Allah (ﷺ) asked
    beyond that t(that => beyond that (that
    the prophet j|| => the prophet (ﷺ)
    horizontally)l => horizontally).
    (Ṣaḥīḥ)I (Ṭāwūs) => (Ṣaḥīḥ) I (Ṭāwūs)
    (Mawḍūʿ')A => (Mawḍūʿ) A
    from)a al-Baydāʾ => from) al-Baydāʾ
    stripedwithsilk),wearing => striped with silk), wearing
    Glory and ]Honour => Glory and Honour
    (4:24).sent a => (4:24). sent a
    Prophet!why => Prophet! why
    refuge.with => refuge with
    related to.me => related to me
    people.of => people of
    what should.he => what should he
    of you.who => of you who
    three.times => three times
    Da.wud => Dāwūd
    Messenger.as => Messenger as
    transmitted.it => transmitted it
    what was.in => what was in
    that abe came to => that she came to
    apart from amadan until => apart from Ramaḍān until
    Taymāʾ ang Arīḥāʾ => Taymāʾ and Arīḥāʾ
    or the ang I said => or the angel said
    the tents ans asked => the tents and asked
    Masjid, ans the people => Masjid, and the people
    What can ashe-camel's child => What can a she-camel's child
    a brot'ier, Allah => a brother, Allah
    over-burhened => over-burdened
    It has een read => It has been read
    God-fearirg => God-fearing
    fromt eh Quran => from the Quran
    reliable han this => reliable than this
    be upon hin) => be upon him)
    Dāwūd hin al-Ḥuṣayn => Dāwūd ibn al-Ḥuṣayn
    Jābir hin Yazīd hin al-Aswad => Jābir ibn Yazīd ibn al-Aswad
    being hished from => being finished from
    drink ifi vessels => drink in vessels
    quickly ift three => quickly in three
    share ina slave => share in a slave
    from Said ihn al-Musayyab => from Saʿīd ibn al-Musayyab
    said, ‘lbn Khaṭal => said, ‘Ibn Khaṭal
    I saw'lbn ʿUmar => I saw Ibn ʿUmar
    Maqām-lbrahim => Maqām Ibrāhīm
    with her lef. => with her leg.
    non-mentrual => non-menstrual
    his mumur were => his murmurs were
    Our -naternal uncle => Our maternal uncle
    ninty-nine => ninety-nine
    date-palin tree => date-palm tree
    paml-trees => palm-trees
    Then he rec 'The => Then he recited, 'The
    self-respectidg => self-respecting
    signet-rin fell => signet-ring fell
    He sai: => He said:
    himself sel-sufficient => himself self-sufficient
    sevety-thousand => seventy thousand
    white silk and sya: => white silk and say:
    I head Ibn ʿAbbās sya: => I heard Ibn ʿAbbās say:
    that-tnan passed => that man passed
    whole some, thrist-quenching => wholesome, thirst-quenching
    (vib-ating) => (vibrating)
    asked whe he there => asked whether there
    Then, whe we were => Then, when we were
    Jābir b. samurah => Jābir ibn Samurah
    that samurah said => that Samurah said
    'O ishmael's mother => 'O Ishmael's mother
    non-Musim => non-Muslim
    Jābir Sair: => Jābir said:
    Sajdatus-Sabw => Sajdatus-Sahw
    the two Sads to => the two Saʿds to
    ash-Shabbi said => ash-Shaʿbī said
    "I was sitting with 'Uthan => "I was sitting with ʿUthmān
    as-Swad i.e. => as-Sawād i.e.
    The ‘Umarh has => The ʿUmrah has
    Hārūn ibn Abī Walki-who is Hārūn ibn ʿAntarah -narrated from his father, form => Hārūn ibn Abī Wakīʿ - who is Hārūn ibn ʿAntarah - narrated from his father, from
    ʿAbd Alah ibn => ʿAbdullāh ibn
    Messenger of Alah => Messenger of Allah
    due to Alah => due to Allah
    Abuy yā fur => Abū Yaʿfūr
    for Ḥajj Afrad => for Ḥajj Ifrād
    al-Khath 'ami => al-Khathʿamī
    people of al-Al-Arud => people of al-ʿArūḍ
    ʿAbd Mutawakkil an-Najl => Abū al-Mutawakkil an-Nājī
    (of the battle) of Uhad => (of the battle) of Uḥud
    man haulahia (who => man ḥawlahā (who
    are the aidera (lvi. 4) => are the aiders (lxvi. 4)
    a hall datefruit => a half datefruit
    just aa rocks => just as rocks
    Geschichte ae arabischen => Geschichte der arabischen
    easily ai you => easily as you
    sprout aj does => sprout as does
    by Allah?" ʿĪsā, aj said => by Allah?" Usāmah said
    I got ap by => I got up by
    on the ay (of => on the day (of
    he would ay his => he would lay his
    Muṣʿab b saʿd => Muṣʿab ibn Saʿd
    Wāʾil b, ḥujr => Wāʾil ibn Ḥujr
    ʿUmar b, al-Khaṭṭāb => ʿUmar ibn al-Khaṭṭāb
    Hammām b, al-Ḥārith => Hammām ibn al-Ḥārith
    the people bf responsibility => the people of responsibility
    and I bn jurayj => and Ibn Jurayj
    peace bo upon => peace be upon
    no god bt Allah => no god but Allah
    no god bu Allah => no god but Allah
    (use) bu been => (use) has been
    hadith bu been => hadith has been
    Wuḍūʾ, bu they => Wuḍūʾ, but they
    caused bv the => caused by the
    received bv two => received by two
    so that they cn join => so that they can join
    partner and co worker => partner and co-worker
    I would ct off => I would cut off
    I then hear d a crier => I then heard a crier
    you d offered in => you differed in
    Dhul-Qa' da => Dhul-Qaʿdah
    its Na, di and => its Naḍī and
    ibn Mā di Karib => ibn Maʿdī Karib
    or dn instrument => or an instrument
    a well and e went => a well and he went
    peace e upon => peace be upon
    will not ea (chicken) => will not eat (chicken)
    the Exalt. ed and Glorious. => the Exalted and Glorious,
    Messenger ef Allah => Messenger of Allah
    matter ef Allah => matter of Allah
    came back, eh addressed => came back, he addressed
    until eh stoned => until he stoned
    a wool; en cloak => a woolen cloak
    Lord en join => Lord enjoin
    also has en effect => also has an effect
    but na, es shann => but named shann
    family ex except => family except
    Do not kill him. I f you => Do not kill him. If you
    cut of, f half => cut off, half
    mentioned it fo Suhayl => mentioned it to Suhayl
    'Sit up, fo this => 'Sit up, for this
    And fr whatever => And for whatever
    ft was narrated from Ibn => It was narrated from Ibn
    t was narrated => It was narrated
    to hümn: => to him:
    to see hi when => to see him when
    passed hi and => passed him and
    than hi real => than his real
    upon hi n) one => upon him) one
    that hi father => that his father
    I am of hi, => I am of him,
    said to hi: => said to him:
    uncovered hp to => uncovered up to
    out with hm and => out with him and
    liable to ho broken => liable to be broken
    Mukātab ho has => Mukātab who has
    face of ht Messenger => face of the Messenger
    one of ht Ḥadd => one of the Ḥadd
    ibn Ha ib that => ibn Ḥāṭib that
    not understand il, => not understand it,
    killed, and im as => killed, and I am as
    stoned ti with => stoned it with
    If the wishes ti keep => If he wishes to keep
    Ma, iz ibn => Māʿiz ibn
    Dhul-Hij ja and => Dhul-Ḥijjah and
    Paradise jf we => Paradise if we
    wife jn the => wife in the
    Allah's le said => Allah's Messenger (ﷺ) said
    one than l?" => one than I?"
    women[l] => women[1]
    (Sūrah ll āyāt => (Sūrah 11 āyāt
    The noun le not => The noun is not
    he told mo to => he told me to
    let mo do => let me do
    among mt servants => among my servants
    "O mu son => "O my son
    to mv mother => to my mother
    has bee n narrated => has been narrated
    did not have n mind => did not have in mind
    that in n this => that in this
    sitting n a circle => sitting in a circle
    Suf'ãn ibn => Sufyān ibn
    you nt heard => you not heard
    of Duah, nt to => of Duha, not to
    peace oe upon => peace be upon
    whichever oi them => whichever of them
    chain oi transmitters => chain of transmitters
    11th ol Dhul => 11th of Dhul
    chain ol transmitters => chain of transmitters
    House ol Allah => House of Allah
    pulpit ol Allah's => pulpit of Allah's
    plain oo Ḥudaybiyah => plain of) Ḥudaybiyah
    daughter os Sīrīn => daughter of Sīrīn
    was about os long => was about as long
    upon os as => upon so as
    authority ot => authority of
    Companion ot => Companion of
    Messenger ot => Messenger of
    chain ot => chain of
    atmosphere ot => atmosphere of
    it is ot guilty => it is not guilty
    I p man complained => A man complained
    merchant pf => merchant of
    the course pf his => the course of his
    because pf modesty => because of modesty
    people pf => people of
    lie down pn => lie down on
    properly: then re recited => properly: then he recited
    to re pay his => to repay his
    ibn Ziyād s Abū => ibn Ziyād is Abū
    the Prophet s after => the Prophets after
    bin labūn is s she => bin labūn is a she
    became s near => became so near
    (ﷺ) s recite => (ﷺ) recite
    so much s that => so much so that
    (ﷺ) sa saying: => (ﷺ) as saying:
    (ﷺ) se you? => (ﷺ) see you?
    When se died => When she died
    The Prophet sg asked => The Prophet ﷺ asked
    correct version says si: => correct version says is:
    tanned skin, si I => tanned skin, so I
    and its sn is => and its sin is
    'The su has => 'The sun has
    jihād is t be => jihād is to be
    with which t sent => with which they sent
    "t was said: => "It was said:
    retained te tradition => retained the tradition
    telling them te say => telling them to say
    peace te upon => peace be upon
    that te had => that he had
    from te Khumus => from the Khumus
    Al-Firdaws is ts highest => Al-Firdaws is its highest
    ibn Mas, ud => ibn Masʿūd
    her heard Abū Mas ud => he heard Abū Masʿūd
    chain uf transmitters => chain of transmitters
    authority uf Allah's => authority of Allah's
    Day of Id ul Fiṭr => Day of ʿĪd al-Fiṭr
    envied, un my => envied, in my
    be up (vn him) => be upon him)
    silk go vn => silk gown
    the last wo Rakʿah => the last two Rakʿah
    He wo intends => He who intends
    it ws said => it was said
    It ws narrated => It was narrated
    - ʿ ʿĀṣim => - ʿĀṣim
    Prophet, ʿ¦sa and => Prophet, ʿĪsā and
    Wa'dd hd wa'l-layli izā sajā => Waḍ-ḍuḥā wa'l-layli idhā sajā
    as-Said said => as-Sāʿidī said
    Said al-Musayyab => Saʿīd ibn al-Musayyab
    from Said al-Maqburī => from Saʿīd al-Maqburī
    to Said, "Does => to Saʿīd, "Does
    Abā Said al-Khudrī => Abū Saʿīd al-Khudrī
    She Said, => She said,
    (ﷺ) Said, => (ﷺ) said,
    He Said, 'Say => He said, 'Say
    I Said, 'No => I said, 'No
    He would would pray => He would pray
    the fair prayer prayer => the fair prayer
    second one). They they should => second one). Then they should
    'They they should => 'They should
    earthen jar, for it it => earthen jar, for if it
    He may do do. => He may do so.
    twenty twenty five => twenty five
    does not will will not => does not will, will not
    under under his => under his
    me in In house => me in my house
    'O homosexual!' give him twenty twenty lashes => 'O homosexual!' give him twenty lashes
    legal punishment punishment => legal punishment
    ʿUthmān ʿUthmān ibn => ʿUthmān, ʿUthmān ibn
    smallest smallest, smallest => smallest, smallest, smallest
    Faḍl ibn Ibn ʿAbbās => Faḍl ibn ʿAbbās
    ʿAbd ʿAbd ar-Raḥmān => Abū ʿAbd ar-Raḥmān
    One one occasion => On one occasion
    He He said => He said
    we don know know => we don't know
    the The Prophet => the Prophet
    the The Messenger => the Messenger
    Narrated Narrated => Narrated
    inform him him => inform him
    know about about => know about
    prohibited prohibited, => prohibited,
    until until it flows => until it flows
    uncle came came => uncle came
    scorn my My worship => scorn My worship
    I would would => I would
    he had had given => he had given
    who had had not => who had not had
    Jābir that that the => Jābir that the
    narrated that that the => narrated that the
    no so, for it => not so, for it
    his foreteeth ware => his foreteeth were
    drinking Zam zam water => drinking Zamzam water
    ex­ postulated => expostulated
    (, nay peace => (may peace
    al-Baqarah,"" one => al-Baqarah," "one
    maimed,"" an => maimed," "an
    place.""If => place." "If
    camels, '''' and => camels, and
    half-brotherof the => half-brother of the
    Wakīʿ ‘recived this => Wakīʿ received this
    is my sould' => is my soul,'
    'Ihave performed => 'I have performed
    'Iadjure you => 'I adjure you
    Day of Ressurection' => Day of Resurrection'
    'Restain your => 'Restrain your
    'Verifly, aṣ => 'Verily, aṣ
    It it noteworthy => It is noteworthy
    There some which => There are some which
    bint Wadda' al-Khuzāʿiyyah => bint Wadāʿ al-Khuzāʿiyyah
    Abū Taa'labat ibn al-Khushanī => Abū Thaʿlabah al-Khushanī
    (Umm Sulaims’) => (Umm Sulaym’s)
    Has Shubayb narrated it => Has Shabīb narrated it
    Dhul-I-Iijah => Dhul-Ḥijjah
    "Ishtimāl-Assama " => "Ishtimāl aṣ-Ṣammāʾ"
    Dhatu-ʿIrq => Dhāt ʿIrq
    ar-Rubi' bint Mu'awadh => ar-Rubayyiʿ bint Muʿawwidh
    the Firdausal-ala => al-Firdaws al-Aʿlā
    ʿId-ul-Fiṭr and ʿId-ul-Aclha => ʿĪd al-Fiṭr and ʿĪd al-Aḍḥā
    Dhatun-Niṭāqayn => Dhāt an-Niṭāqayn
    'Dhatun-Niṭāq' => 'Dhāt an-Niṭāq'
    Dhatin-Niṭāqayn => Dhāt an-Niṭāqayn
    Dhatan- Nitaqaln => Dhāt an-Niṭāqayn
    Thaniyatal-Wadāʿ => Thaniyyat al-Wadāʿ
    "Al-Masjid-ul-Aqs-a => "Al-Masjid al-Aqṣā
    'al-Qama ibn Waqqāṣ => ʿAlqamah ibn Waqqāṣ
    "Aqr (or) Halq! => "ʿAqrā (or) Ḥalqā!
    'Khaybat-ad-Dahri => 'Khaybat ad-Dahr
    Dhatur-Riqāʿ => Dhāt ar-Riqāʿ
    'Habalal-Ḥabalah" => "Ḥabal al-Ḥabalah"
    of Masihud-Dajjāl => of al-Masīḥ ad-Dajjāl
    delayed Tawafuz-Ziyārah => delayed Ṭawāf az-Ziyārah
    killing Dhit-Tufytain => killing Dhuṭ-Ṭufyatayn
    reached as Suhba, => reached aṣ-Ṣahbāʾ,
    ibn Sulaymaz-Zuraqī => ibn Sulaym az-Zuraqī
    Abū Qatadaal-Anṣārī => Abū Qatādah al-Anṣārī
    Abī Bakrat Muzdalifah => Abī Bakr at Muzdalifah
    ibn Sabraal-Juhanī => ibn Sabrah al-Juhanī
    al-Bara'b Mālik => al-Barāʾ ibn Mālik
    al-Adbi' was => al-ʿAḍbāʾ was
    Is it not Dha'l-Ḥijjah => Is it not Dhul-Ḥijjah
    said:" Ala'l-Islam" or," Ala'l-Jihād" => said:" ʿalal-Islām" or," ʿalal-Jihād"
    Khallād ibn Raf' ibn Mālik => Khallād ibn Rāfiʿ ibn Mālik
    Allāhi Rabil-ʿĀlamīn => Allāhi Rabbil-ʿĀlamīn
    ('Alaqul-Qirbah) => (ʿAlaq al-Qirbah)
    two Jadh ahs => two Jadhaʿahs
    'Ḥayya Alal Falāḥ => 'Ḥayya ʿalal-Falāḥ
    sale of Habalil-Ḥabalah => sale of Ḥabal al-Ḥabalah
    And Hababil-Ḥabalah => And Ḥabal al-Ḥabalah
    Jawāmiʿ al-Kalam => Jawāmiʿ al-Kalim
    as-Sa'ab ibn Farrūkh => as-Sāʾib ibn Farrūkh
    it from al-Ahkam => it from al-Ḥakam
    he is from al-Marwaz => he is from Marw
    Abū as-Safr narrated => Abū as-Safar narrated
    al-Wald abū 'Utthman al-Mada'ini => al-Walīd Abū ʿUthmān al-Madanī
    Mitharatil-Urjawan => Mītharat al-Urjuwān
    army of Dhatis-Salāsil => army of Dhāt as-Salāsil
    Narrated al-Awza: => Narrated al-Awzāʿī:
    Kuraibthe freed => Kurayb the freed
    He'said => He said
    reported Allal a Messenger => reported Allah's Messenger
    Mu'ddh's => Muʿādh's
    Katheerun-Nawwāʾ => Kathīr an-Nawwāʾ
    'Abbul-Jabbār => ʿAbd al-Jabbār
    Abdulr-Raḥmān => ʿAbd ar-Raḥmān
    'Ai'dhullah ibn => ʿĀʾidhullāh ibn
    al-Ma'idaor al-Anʿām => al-Māʾidah or al-Anʿām
    Rubai'bint => Rubayyiʿ bint
    ar-Rabi'bint => ar-Rubayyiʿ bint
    'Adb Allah ibn => ʿAbdullāh ibn
    Ibn Abī Dumairah => Ibn Abī Ḍumayrah
    lived in Ayliya => lived in Īliyā
    the side of Kida’ when => the side of Kudā when
    singing girls of al-Maqis => singing girls of Miqyas
    reached Rauba' the => reached ar-Rawḥāʾ, the
    at Ta'bin and => at Taʿhin and
    ʿAmr ibn Jawth => ʿAmr ibn al-Jamūḥ
    Haris (a kind => Ḥays (a kind
    which are the two, Harras. => which are the two Ḥarrahs.
    chief was Aimi' ibn => chief was Īmāʾ ibn
    to be Maffu'. => to be Marfūʿ.
    bint Yazīd ibn Sakary => bint Yazīd ibn as-Sakan
    word Zurra (grain) in place of Zarra (atom) => word Dhurah (grain) in place of Dharrah (atom)
    the authority of Nabra (the => the authority of Abū Naḍrah (the
    ʿĀmir ibn Rabl‘a => ʿĀmir ibn Rabīʿah
    "Süw'a Dhāt al-Bain => "Sūʾa Dhāt al-Bayn
    Banū Mais ibn => Banū Maʿīṣ ibn
    and Manbin ʿAdī => and Maʿn ibn ʿAdī
    Qarnath-Tha-alib => Qarn ath-Thaʿālib
    al-Akh-Shabain => al-Akhshabayn
    al-Kaʿbah al-Yama-niya => al-Kaʿbah al-Yamāniyah
    Ibn Saiyyah's mother => Ibn Ṣayyād's mother
    Umayyah Ablin-Naḍr => Umayyah Abū an-Naḍr
    Alu’ ʿAqīl narrated => Abū ʿAqīl narrated
    as-Sa'-ib ibn => as-Sāʾib ibn
    ʿUtbah ibn ʿAbd Sulamain => ʿUtbah ibn ʿAbd as-Sulamī
    ibn Halhalaad-Dīlī => ibn Ḥalḥalah ad-Dīlī
    al-Faji' ibn => al-Fujayʿ ibn
    Narrated Rait' ibn => Narrated Rāfiʿ ibn
    ibn Muz'unliving in => ibn Maẓʿūn living in
    the Exalted'and Majestic => the Exalted and Majestic
    peace be'apon him => peace be upon him
    peace be'upon him => peace be upon him
    Then'he commanded => Then he commanded
    maternal'uncle => maternal uncle
    [Al-Bukhariand Muslim] => [Al-Bukhārī and Muslim]
    'Hepulled => ' He pulled
    I'dashed => I dashed
    I'heard => I heard
    'Whoeve spends => 'Whoever spends
    (Dai'f) => (Ḍaʿīf)
    camel and Eet out => camel and set out
    pray two Rak; ah => pray two Rakʿahs
    on the day of Idal-Aḍḥā => on the day of ʿĪd al-Aḍḥā
    ibn an-Nah-ham => ibn an-Naḥḥām
    ash-Shikh-khir => ash-Shikhkhīr
    al-Ash-hali => al-Ashhalī
    Lu-ayy => Luʾayy
    'La Ilahaillallah => 'Lā ilāha illallāh
    asked Ibb ʿAbbās => asked Ibn ʿAbbās
    from Ihn Abū Rāfiʿ => from Ibn Abī Rāfiʿ
    ibn Milk used => ibn Mālik used
    Mu 'awiyah => Muʿāwiyah
    Shu 'aib => Shuʿayb
    al-Mughirahbin => al-Mughīrah ibn
    'Amrbin => ʿAmr ibn
    'Abudl-Malik => ʿAbd al-Malik
    'Adbur-Raḥmān => ʿAbd ar-Raḥmān
    Mu'adhbin Jabal => Muʿādh ibn Jabal
    ʿUmar ibn Adbul-ʿAzīz => ʿUmar ibn ʿAbdul-ʿAzīz
    Sa'eedbin Musayyab => Saʿīd ibn al-Musayyab
    al-Ala'was => al-ʿAlāʾ was
    ibn Yarbu'who => ibn Yarbūʿ who
    and Dabbik ibn ʿUthmān => and aḍ-Ḍaḥḥāk ibn ʿUthmān
    Al-Bira' (ibn => Al-Barāʾ (ibn
    but al-Hadra' made => but al-Ḥadhdhāʾ made
    Dhul'I-Ḥijjah => Dhul-Ḥijjah
    Abū as-Salld al-Khudrī => Abū Saʿīd al-Khudrī
    the Bi'l-Muṣṭaliq => the Banū al-Muṣṭaliq
    say Inshii' Allah => say in shāʾ Allāh
    Abū Asha'sha: => Abū ash-Shaʿthāʾ:
    adh-Dhakw-ānī => adh-Dhakwānī
    al-Aqwa': => al-Akwaʿ:
    Hijaratuz-Zayt => Ḥijārat az-Zayt
    Jumad (Ath-Tham) => Jumādā (ath-Thānī)
    Jumad (ath-thani) => Jumādā (ath-Thānī)
    'A ishah => ʿĀʾishah
    Hjijatun Mabrūrah => Ḥajjatun Mabrūrah
    Narrated Maimuma => Narrated Maymūnah
    the time of the Sahri) => the time of the Saḥūr)
    was emancipated. Sbe => was emancipated. She
    Dhul-Hij ja => Dhul-Ḥijjah
    him, ’’Send me => him, “Send me
    'Look'' I looked => 'Look' I looked
    'Al-Hallul-Murtaḥil'' He => 'Al-Ḥāll al-Murtaḥil.' He
    al-Hallul-Murtaḥil?' => al-Ḥāll al-Murtaḥil?'
    Messenger of Allah (SWT) said: “ʿUthmān => Messenger of Allah (ﷺ) said: “ʿUthmān
    ʿUmar ibn al-Khaṭṭāb (s) said => ʿUmar ibn al-Khaṭṭāb (رضي الله عنه) said
    Abū Tha''Aabah al-Khushanī => Abū Thaʿlabah al-Khushanī
    12 sa of cadhq => 12 ṣāʿ of ʿadhq
    {SAW} => (ﷺ)
    " Wa'dd hd wa'l-layli izā sajā => " Waḍ-ḍuḥā wal-layli idhā sajā
    Asmāʾ daughter of 'Unays => Asmāʾ daughter of ʿUmays
    Maʿqil al-Muzn when => Maʿqil al-Muzanī when
    asked Zir ibn Ḥubaysh => asked Zirr ibn Ḥubaysh
    On that, Zir said => On that, Zirr said
    from Abn ibn ʿUthmān => from Abān ibn ʿUthmān
    Abū Huraim reported => Abū Hurayrah reported
    Sulaimah ibn Yasār => Sulaymān ibn Yasār
    Rāfiʿ ibn Khudayj => Rāfiʿ ibn Khadīj
    sent Busaysah as a spy => sent Busbasah as a spy
    Narrated ath-Thalabb => Narrated at-Talibb
    Ibn ath-Thalabb => Ibn at-Talibb
    from Tamīm and 'Adu, Then => from Tamīm and ʿAdī. Then
    al-Asbah. means => al-Iṣbāḥ means
    Jundub b- Janada => Jundub ibn Junādah
    from Ibr. Shihāb => from Ibn Shihāb
    Ḥajj al-Mabrir => Ḥajj al-Mabrūr
    ʿAmr ibn Sa'eeds reply => ʿAmr ibn Saʿīd's reply
    Mahna' is reliable => Muhannā is reliable
    al-Uala (the first) => al-Ūlā (the first)
    and Shafi' transmitted => and Shāfiʿī transmitted
    Mālik ibn Sa'sa' that => Mālik ibn Ṣaʿṣaʿah that
    Dhul-l--Khulasa => Dhul-Khalaṣah
    Ghazwa-t along => Ghazwahs along
    Saʿīd A]-Maqburl => Saʿīd al-Maqburī
    Hijaratuz-Zayt*is => Ḥijārat az-Zayt* is
""".strip().splitlines())


def edged(text):
    """The words as they stand, never the end or the start of a longer word."""
    return (rf"(?<![{L}ʿʾ])" if text[0].isalpha() else "") + re.escape(text) + (rf"(?![{L}ʿʾ])" if text[-1].isalpha() else "")


LOOSED = [(words, re.compile(edged(words))) for words in sorted(LOOSE, key=len, reverse=True)]
# Words the scan misread, "mrneritorious", "arenibbled by rats", "peace be upou him" (2026-12-26): found as the words no dictionary
# and no other hadith knows, each read in its own sentence, and each name checked against the hadith's Arabic.
MISSPELT = json.loads((Path(__file__).parent / "hadith_english_misspelt.json").read_text(encoding="utf-8"))
A_WORD = re.compile(r"(?<![\w'’‘ʿʾ-])[A-Za-z](?:[A-Za-z'’]*[A-Za-z])?(?![\w'’ʿʾ-])")
# Names spelt so only once or twice in all the books, "Zubary", "Mu'aqiyah", "ath-Thalabb" (2026-12-26): each read beside the
# Arabic of its own hadith. The sign that stood for ʿ or ʾ goes with the old spelling.
RARE = json.loads((Path(__file__).parent / "hadith_english_names_rare.json").read_text(encoding="utf-8"))
A_NAME = re.compile(r"(?<!\w)(['’‘`]?)([A-Za-z][A-Za-zãü]*(?:['’‘][A-Za-z]+)*)(['’‘]?)(?!\w)")


def rarely(m):
    new = RARE.get(m[2])
    if new is None and m[2][-2:] in ("'s", "’s") and m[2][:-2] in RARE:
        new = RARE[m[2][:-2]] + m[2][-2:]
    return new and ("" if new[0] == "ʿ" else m[1]) + new + ("" if new[-1] in "ʿʾ" else m[3])


TWICE = "the of and to a in is was he or by with from be said they told not I when".split()
TIDY = [(re.compile(pattern), new) for pattern, new in (
    (r"\bAllah(?:['\"’]?[.;]?|['’]&|\]) ?s(?= (?:Messenger|Apostle|messenger|apostle|Book))(?<!Allah's)(?<!Allah’s)", "Allah's"),     # "Allah s Apostle", "Allah'. s Messenger"
    (r"\bAllah'&(?= Messenger)", "Allah's"), (r"\bGod s(?= )", "God's"), (r"\b(Saʿd)'\. s\b", r"\1's"), (r"\bMuʿāwiyah s\b", "Muʿāwiyah's"),
    (rf"(?<=[{L}ʿʾ]{{2}} )b[.,;]*,? (?=[ʿ]?[{CAP}])", "ibn "),                                                                  # "Ubayy b, Kaʿb", "ʿUmar b., Khaṭṭāb"
    (r"\bSaid(?= said\b)", "Saʿīd"),                                                                                           # Muwatta Malik's Saʿīd ibn al-Musayyab
    (r"(?<=\d )sa\b|(?<=hundred )sa(?=\))|(?<=aforementioned )sa\b|(?<=the )sa(?= of the Prophet)|(?<=their )sa(?= and mudd)|(?<=our )sa(?= and )", "ṣāʿ"),
    (r"\bex\u00ad postulated\b", "expostulated"), (r"(?<=\bal)\u00ad(?=ʿ)", "-"), (r"- \u00ad ", "- "), (r"\u00ad\u00ad+ ?", ""),       # hyphens no screen draws, in Aḥmad
    (r" \u00ad(?=[,)])", ""), (r"(?<=عنه) \u00ad (?=[a-z])", " "), (r"\u00ad(?=رضي)", ""), (r" ?\u00ad ?", " - "),
    (r"\[\?\? or (Saʿī?d)\]", r"[or \1]"), (r" ?\[\?\?\]", ""),                                                                  # "Baqīʿ [??]", in Bukhārī
    (r"‘‘", "“"), (r"’’(?!’)", "”"), (r'""(?!")', '"'), (r"(?<!')'''(?!')", "'\""), (r"(?<!')''(?!')", '"'),                       # two marks for one
    (r"\(, (?=(?:may|Allah|ʿ))", "("), (r"\(\. (?=(?:i\.e|Ḥajj))", "("), (r"(?<=[a-zāīūʿʾ]{3}) \.(?=[\"”']|$)", "."),
    # The salutation in square or curly brackets, 1,013 times in Nasāʾī; bare, or as "(S)", in Tirmidhī; "(rad)" in Bulūgh (2026-12-26).
    (r"[\[{]SAW[\]}]", "(ﷺ)"), (r"(?<=Messenger of Allah )SAW\b|(?<=Prophet )SAW\b|(?<=\. His )SAW\b", "(ﷺ)"), (r"\[SWT\]", "(SWT)"),
    (r"(?<=Prophet )\([Ss]\)|(?<=Messenger )\([Ss]\)|(?<=Apostle )\([Ss]\)|(?<=Allah )\([Ss]\)|(?<=\b[Hh]e )\(S\)", "(ﷺ)"), (r"\(ﷺ\) ﷺ", "(ﷺ)"),
    (r"\ANarrated \(rad\): ", ""), (r"(?<=Messenger )\(rad\)", "(ﷺ)"), (r"\(rad\)", "(RA)"),
    # A grade at the end of a text as the scan read it: "(Shih)", "(Hahan)", "(Dar'if)"; and what was stuck on after it.
    (r"(?<=\)) (?:Chapt?er \d+\. [^.]+|Dies)\Z", ""), (r"\s+Chapter 16a\Z", ""), (r"\n\nالْمُغِيرَةِ بْنِ شُعْبَةَ، أَنَّ رَسُولَ(?s:.+)\Z", ""),
    (r"\((?:Shih|Shah|Shāh|Shahih|Sahib|Sahaih|Sahah|Sihah|Shaih|Hasah|Ḥaṣāh|ṣaḥīḥ)\)(?=:?\Z)", "(Ṣaḥīḥ)"), (r"(?<=\(Ṣaḥīḥ\)):\Z", ""),
    (r"\((?:Hahan|Hassan|Ḥassān|Hssan)\)(?=\Z)", "(Ḥasan)"), (r"\((?:Da'? ?'?if|Dar'if|Dai'f)\)(?=\Z)", "(Ḍaʿīf)"),
    (r"(?<=\(Ṣaḥīḥ )Maqtu(?=\))|(?<=\(Ḥasan )Maqtu(?=\))", "Maqṭūʿ"), (r"\(Mawḍūʿ'\)", "(Mawḍūʿ)"),
    # A mark left at the very end: "…out of arrogance.’“", "…and drink.“", "Yalamlam.;".
    (r"’“\Z", "’”"), (r"”‘“?\Z", "”’"), (r"(?<=[a-z][.?])“\Z", "”"), (r"(?<=[.)’'])\s“\Z", ""), (r"(?<=”),\Z", ""), (r"(?<=\.);\Z", '"'), (r"(?<=\(Kawthar\));\Z", "."), (r"(?<=ṣāliḥīn\)\.)O\Z", ""),
    # The salutation in square or curly brackets, 1,013 times in Nasāʾī; bare, or as "(S)", in Tirmidhī; "(rad)" in Bulūgh (2026-12-26).
    (r"[\[{]SAW[\]}]", "(ﷺ)"), (r"(?<=Messenger of Allah )SAW\b|(?<=Prophet )SAW\b|(?<=\. His )SAW\b", "(ﷺ)"), (r"\[SWT\]", "(SWT)"),
    (r"(?<=Prophet )\([Ss]\)|(?<=Messenger )\([Ss]\)|(?<=Apostle )\([Ss]\)|(?<=Allah )\([Ss]\)|(?<=\b[Hh]e )\(S\)", "(ﷺ)"), (r"\(ﷺ\) ﷺ", "(ﷺ)"),
    (r"\ANarrated \(rad\): ", ""), (r"(?<=Messenger )\(rad\)", "(ﷺ)"), (r"\(rad\)", "(RA)"),
    # A grade at the end of a text as the scan read it: "(Shih)", "(Hahan)", "(Dar'if)"; and what was stuck on after it.
    (r"(?<=\)) (?:Chapt?er \d+\. [^.]+|Dies)\Z", ""), (r"\s+Chapter 16a\Z", ""), (r"\n\nالْمُغِيرَةِ بْنِ شُعْبَةَ، أَنَّ رَسُولَ(?s:.+)\Z", ""),
    (r"\((?:Shih|Shah|Shāh|Shahih|Sahib|Sahaih|Sahah|Sihah|Shaih|Hasah|Ḥaṣāh|ṣaḥīḥ)\)(?=:?\Z)", "(Ṣaḥīḥ)"), (r"(?<=\(Ṣaḥīḥ\)):\Z", ""),
    (r"\((?:Hahan|Hassan|Ḥassān|Hssan)\)(?=\Z)", "(Ḥasan)"), (r"\((?:Da'? ?'?if|Dar'if|Dai'f)\)(?=\Z)", "(Ḍaʿīf)"),
    (r"(?<=\(Ṣaḥīḥ )Maqtu(?=\))|(?<=\(Ḥasan )Maqtu(?=\))", "Maqṭūʿ"), (r"\(Mawḍūʿ'\)", "(Mawḍūʿ)"),
    # A mark left at the very end: "…out of arrogance.’“", "…and drink.“", "Yalamlam.;".
    (r"’“\Z", "’”"), (r"”‘“?\Z", "”’"), (r"(?<=[a-z][.?])“\Z", "”"), (r"(?<=[.)’'])\s“\Z", ""), (r"(?<=”),\Z", ""), (r"(?<=\.);\Z", '"'), (r"(?<=\(Kawthar\));\Z", "."), (r"(?<=ṣāliḥīn\)\.)O\Z", ""),
    (rf"\b({'|'.join(TWICE)})(?: \1)+\b(?![-'’])", r"\1"),                                                                          # "of of Allah", "from from Hishām"
    (r"\bi\.e \.,", "i.e.,"),                                                                                                  # "[i.e ., five"
    (r"(?<![\w.])(?!i\.e\.(?!\.))i(?:\. ?|, ?| )e(?:\.\.(?!\.)|[.,](?![.,])|(?![\w.,]))(?!\w)", "i.e."), (r"(?<![\w.])I,e,", "i.e."),
    (r"(?<=\()I\.e(?= )", "i.e."),
    (r"[,;]:(?![;])", ":"), (r":;(?= )", ":"), (r"(?<!:)::(?!:)", ":"), (r",,+", ","),
    (r"([?!])\.(?!\.)", r"\1"),
    (r"(?<=[^\s.])\.,(?=['\"”’])", "."), (r"(?<=[a-zāīūʿʾḥṣḍṭẓ]{3})(?<!etc)(?<!viz)(?<!bid)(?<!upp)\.,(?= [a-z(])", ","), (r"(?<=[a-zāīūʿʾḥṣḍṭẓ]{3})(?<!etc)(?<!bid)(?<!upp)\.,(?= ['‘]?[A-Z])", "."),
    (r",\.(?!\.)(?= [A-ZʿĀ\"“'‘])", "."), (r",;(?= [A-Z])", "."), (r",;(?= [a-z])", ","),
    (r"\betc\.\.(?!\.)", "etc."),
    (r"(?<=:) ?”(?=[A-Za-z])", " “"), (r"\b(write|asked him|He said)”(?=[A-Z])", r"\1 “"), (r"\A”(?=[A-Z])", "“"),               # a closing mark that opens
    (rf"(?<=[)\]][.,;:])(?=[{L}ʿ]{{2}})", " "), (rf"(?<=[)\]]”)(?=[A-Zʿ][{L}])", " "), (rf"(?<='”)(?=[A-Z][{L}])", " "),
    (rf"(?<=[{L}ʿʾ]\])(?=[{L}ʿ]{{2}})", " "), (rf"(?<=[{L}ʿʾ][.?!])(?=ʿ[{CAP}])", " "), (r"(?<=”\?)(?=ʿ)", " "),
    (rf"(?<=[{L}ʿʾ’'s])(?=\(ﷺ\))", " "), (rf"(?<=[{L}ʿʾ])(?=[(]رضي)", " "), (r"\{(?=رضي)", "("), (r"(?<=رضي الله عنه)[\]}]", ")"),
    (r"(?<=رضي الله عنه\))(?=[a-z])", " "), (r"\(ﷺ\) \(ﷺ\)", "(ﷺ)"),
)]
# Two words, or more, run together, most of them in Malik and in Muslim: "leave off from prayerfor that much".
JOINED = {"".join(words.split()): words for words in """year of, bless him, either of, grandmother does, enough for, city doing,
    inherit from, returned to, trace of, water and, was with, prayer for, measure of, not the type of, before taking, me from, time of,
    order the, against him, not sent down, ask for help, prayer and, even though, prayer again, his face, his forehead, prayer of, the first,
    one who, time and, it from, have to, the fast, another flow, permissible for, the animal, whole of, stone the, unlawful and, them just,
    was sent, noon prayer, the side, neck and, world and, fear from, the word, shall not, neither marry, create until, she said, you have,
    his woman, whole mankind, used to, and say, to exchange, camel for, the hadith, men from, left him, us before, expedition and, were to,
    years old, a singing, people of, peace be, the same, collected hair, take away, the narrator, difficulty he, round he, said prayer,
    take evil, which thou, will come, who were, which is, him with, will never, than that, when you, home and, you absolute, approach of,
    those who, pleased with, divorced his, pebbles and, reported that, pregnant she, their hands, another time, there would, Allah when,
    day when, Messenger one, give them, most handsome, all right, camel and, with some""".replace("\n", " ").split(",") for words in [" ".join(words.split())]}
JOINT = re.compile(rf"(?<![{L}ʿʾ'’\-])(?:{'|'.join(sorted(JOINED, key=len, reverse=True))})(?![{L}ʿʾ'’])", re.I)


def apart(m):
    at, out = 0, []
    for word in {glued.lower(): words for glued, words in JOINED.items()}[m[0].lower()].split():
        out.append(m[0][at:at + len(word)])
        at += len(word)
    return " ".join(out)


# The salutation, typed nine ways: "(S.A.W)", "(SWAS)", "(saas)", "(pbuh)"; and twice over, "(ﷺ) (p.b.u.h)".
SALUTE = re.compile(r"(?:\(ﷺ\) )?\((?:s\.?a\.?w\.?s?\.?|swas|saas|sawa|pbuh|p\.b\.u\.h\.?)\)", re.I)
# A space the typist left out: "Allah(ﷺ)", "fifty(Camels)", 'said:"The', "matter,ʿAbdullāh"; not "swoop(ing)".
APART = [re.compile(p) for p in (
    rf"(?<=[{L}ʿʾ]{{2}})(?=\((?:ﷺ|(?!(?:ing|es|s|t|en|d|ed|n|ly|r|er)\))[{L}ʿʾ\d]))",
    rf"(?<=[{L}ʿʾ]{{2}}[:,])(?=[\"“'‘][{CAP}])", rf"(?<=[{L}ʿʾ]{{2}}[,;])(?=[{L}ʿʾ]{{2}})", rf"(?<=[{L}ʿʾ],)(?=0 [{L}ʿ])")]
# A nought or a one typed for the letter: "0 ʿUmar", '"1 saw'; and a small l: "He said: l adjure".
NOUGHT = re.compile(rf"(?<![\d.\-{L}ʿʾ])0 (?=[{L}ʿ])")
ONE = re.compile(r"(?<![\d.,)”’\]] )(?<![^\s\"“'‘(])1 (?=(?:saw|said|asked|waited|heard|wrote|feel|have|call|opened|did|made|also|am|shall|wish|punish)\b)")
ELL = re.compile(rf"(?<![{L}ʿʾ\d\-])(?<![{L}ʿʾ]['’‘])l (?=[a-z]{{2}})")
# A name in small letters: "Abū saʿīd", "ibn abī". The ages of camels (bint labūn) are words, not names.
SMALL = re.compile(rf"(?<![{L}ʿʾ])((?:Abū|Abī|Umm|[Ii]bn|[Bb]int|Banū|Banī) [ʿʾ]?)(?!lab[ūu]n|makhāḍ|ibn |put )([a-zāīūḥṣḍṭẓ])(?=[{L}ʿʾ]{{2}})")
SMALL_AL = re.compile(rf"(?<![{L}ʿʾ])([Aa][ldnrstzḍṣṭẓ]h?-[ʿʾ]?)(?=(?:khudrī|qadr|fiṭr|khushanī|layth|zuhrī|sāʿidī|walīd|abbās|miqdād|"
                      r"fazārī|ḥusayn|muʾminīn|shām|ṣuffah|ṣafā|marwah|ḥudaybiyah|madinah|kaʿbah|juḥfah|aʿmash|taymī|ansī|baydāʾ|"
                      r"fātiḥah|anfāl|anʿām|māʾidah|kawthar|ikhlāṣ|aʿlā|khiḍr|nawwās|ṣiddīq|firdaws|dajjāl|muṣaffā|ḥijāb|"
                      rf"jāhiliyyah|islam|jamal|yadayn)(?![{L}ʿʾ]))([a-zāīūḥṣḍṭẓ])")


# A capital inside a word, behind the sign the marks gave it: "AwzāʿĪ", "SaʿĪd", "DĀwūd", "al-KHudrī" (2026-12-26). A heading
# all in capitals (RAKʿAHS) keeps them, and two words run together ("thisʿAbdullāh") are in LOOSE.
INNER = re.compile(rf"(?<![{L}ʿʾ])(?=[{L}ʿʾ]*[a-zāīūḥṣḍṭẓ])[{L}ʿʾ]*[{L}][ʿʾ][{CAP}][{L}ʿʾ]*")
TWO = re.compile(rf"(?<![{L}ʿʾ])([ʿʾ]?[{CAP}])([{CAP}])(?=[ʿʾ]?[a-zāīūḥṣḍṭẓ])")


def lowered(m):
    return re.sub(rf"(?<=[{L}][ʿʾ])[{CAP}]", lambda c: c[0].lower(), m[0])


# The blessing on the Prophet and his family, in the letters it is said in. Six books had آل as the name ʿAlī, or as "all",
# and حميد as "Ḥāmidūn".
BLESSING = [(re.compile(pattern), new) for pattern, new in (
    (r"\bAll?h?ahh?umm?a(?=\b|(?:gh|ft|hd|sh|kt|j|nf|b|h)[a-zāīūḥṣḍṭẓ]*)", "Allāhumma"), (r"\b(?:Alahumma|Allhumma|Allahuma)\b", "Allāhumma"),
    (r"(?<=ṣalli )ʿAlā\b|(?<=[Bb]ārik )ʿAlā\b|(?<=ṣallayta )ʿAlā\b|(?<=bārakta )ʿAlā\b", "ʿalā"), (r"\b[Ww]a ?ʿ[Aa]lā (?=(?:all|Āli|ʿalī|āli|'āli)\b)", "wa ʿalā "),
    (r"\b(ʿ[Aa]lā|wa) (?:all|Āli|ʿ[aā]lī|'āli) (?=Muḥ?ammad|Ibrāh)", r"\1 āli "), (r"ʿalā ʿ[aā]lī [Aa]b[īū] [Aa]wfā", "ʿalā āli Abī Awfā"),
    (r"\bāli Muhammaddin\b", "āli Muḥammadin"), (r"\bMuḥammad in wa\b", "Muḥammadin wa"), (r"(?<=Muḥammadin )ʿAbdika\b", "ʿabdika"),
    (r"\b([Kk]amā)-? (?:ṣall?ayta|ṣalaita|sal-laita) (?=ʿalā)", r"\1 ṣallayta "), (r"\bkamā ṣallayta Ibrāhīm\b", "kamā ṣallayta ʿalā Ibrāhīm"),
    (r"\bAllāhumma ṣali ʿalā\b", "Allāhumma ṣalli ʿalā"), (r"\bʿalā Abrahima\b", "ʿalā Ibrāhīma"), (r"\bkamabarakta\b", "kamā bārakta"), (r"\bwa dhuriyatti\b", "wa dhurriyyatihi"),
    (r"\bwa barakaala Muḥammad\b", "wa bārik ʿalā Muḥammad"), (r"\bwa barakah ʿalā Muḥammad\b", "wa bārik ʿalā Muḥammad"), (r"(?<=azwājihi wa )alihi\b", "ālihi"),
    (r"\bkamā baraktaala ?āli\b", "kamā bārakta ʿalā āli"), (r"\bkamā baraktaalaali\b", "kamā bārakta ʿalā āli"), (r"\. Fi'l ʿālamīn, innaka", " fi-l-ʿālamīn, innaka"),
    (r"\b[Ii]nnaka (?:[Ḥḥ]ām[iī]dūn|[Hh]amid[ua][mn]|Hamidu'm)(?: - | |-)[Mm][Aa]jīd\b", "innaka Ḥamīdun Majīd"), (r"(?<=Muḥammadin )Wa ʿalā āli\b", "wa ʿalā āli"), (r"(?<=Majīd, )Wa bārik\b", "wa bārik"),
    (r"\bL[aā]-ʿamru-llāh(i?)\b", r"La-ʿamru-llāh\1"),
)]


def once(arabic, t, log, table):
    t.sub(SLIP, lambda m: SLIPS[m[0]])
    for words_, pattern in LOOSED:
        if words_ in t.now:
            t.sub(pattern, lambda m: LOOSE[m[0]])
    if any(m[0] in MISSPELT for m in A_WORD.finditer(t.now)):
        t.sub(A_WORD, lambda m: MISSPELT.get(m[0]))
    if any(rarely(m) for m in A_NAME.finditer(t.now)):
        t.sub(A_NAME, rarely)
    for pattern, new in TIDY:
        t.sub(pattern, lambda m, new=new: m.expand(new))
    t.sub(JOINT, apart)
    t.sub(SALUTE, lambda m: '(ﷺ)')
    for pattern in APART:
        t.sub(pattern, lambda m: ' ')
    t.sub(NOUGHT, lambda m: 'O ')
    t.sub(ONE, lambda m: 'I ')
    t.sub(ELL, lambda m: 'I ')
    t.sub(SMALL, lambda m: m[1] + m[2].upper())
    t.sub(SMALL_AL, lambda m: m[1] + m[2].upper())
    for pattern, new in GLUE:
        t.sub(pattern, new)
    t.replaced(MARKS.marked(arabic, t.now, table=table))
    t.sub(TASHAHHUD, lambda m: m[1] + 'ashahhud')
    t.sub(HYPHEN, lambda m: m[1] + ' ')
    t.sub(ABDALLAH, lambda m: 'ʿAbdullāh' if m[1] == 'Abd' else 'ʿUbaydullāh')
    t.sub(ABD, joined(lambda m: 'ʿAbd'))
    t.sub(LAHM, lambda m: 'Ābī al-')
    t.sub(ABU, joined(lambda m: {'u': 'ū', 'i': 'ī'}.get(m['h'][-1], '').join((m['h'][:-1], '')) if m['h'][-1] in 'ui' else m['h']))
    t.sub(DHU, lambda m: m['h'] + 'ul-')
    t.sub(UL, joined(lambda m: quote(m) + OWN_HEAD.get(m['h'].lower(), m['h'])))
    t.sub(GAP, lambda m: m[1] + '-')
    t.sub(SPACE, spaced)
    t.replaced(words(t.now, table, log))
    t.sub(IBN, child)
    t.sub(UBAYY, lambda m: 'Ubayy ')
    t.sub(ABI, father)
    t.sub(BANU, lambda m: ('Banī' if m.string[m.end():].startswith(' Isrāʾīl') else 'Banū'))
    t.sub(ARTICLE, said)
    t.sub(MADINAH, lambda m: '')
    t.sub(DUHA, lambda m: f'{m[1]}ḍ-Ḍuḥā')
    t.sub(BI, lambda m: m[1] + 'i ')
    t.sub(EID, lambda m: 'ʿĪd' if m[0][0] == 'I' else 'ʿīd')
    t.sub(AS, lambda m: 'ʿĀṣ')
    for pattern, new in SETTLED:
        t.sub(pattern, lambda m, new=new: m.expand(new))
    for pattern, new in STRAY:
        t.sub(pattern, stray(new) if isinstance(new, dict) else lambda m, new=new: m.expand(new))
    t.sub(INNER, lowered)
    t.sub(TWO, lambda m: m[1] + m[2].lower())


def blessed(t):
    """Last of all, when nothing marks the words again: the passes above would make "āli" the name ʿAlī once more."""
    for pattern, new in BLESSING:
        t.sub(pattern, lambda m, new=new: m.expand(new))


def words(text, table, log=None):
    """Every word in the app's spelling."""
    out, at = [], 0
    for w in MARKS.words_of(text, table):
        p = w['p']
        core = p.strip(Q)
        lead, tail = w['lead'] + p[:len(p) - len(p.lstrip(Q))], p[len(p.rstrip(Q)):] + (w['poss'] or '') + w['trail']
        first, last_ = lead[-1:] if lead[-1:] in SIGN and lead else '', tail[:1] if tail[:1] in SIGN and tail else ''
        old = first + core + last_
        new = spelling(old)
        cut = (len(first), len(last_))
        if not new and (first or last_):
            pass
        if not new and not first and lead[-1:] and lead[-1:] in A and tail[:1] not in A + SIGN:       # 'Abbas
            new, cut = spelling("'" + core), (1, 0)
        if not new and not first and not last_ and core[:1].isupper() and not w['article'] | False and unknown(core):
            new, cut = near(core, table), (0, 0)
            if new and log is not None:
                log[('?', key(core), new)] = log.get(('?', key(core), new), 0) + 1
        if not new or new == key(old):
            continue
        lead, tail = lead[:len(lead) - cut[0]], tail[cut[1]:]
        # an apostrophe that stood for the sign: "bin 'Adiyy", "his Rida'"; not a quotation's own
        if new[0] in SIGN and lead[-1:] and lead[-1] in A and not re.search(rf"[{A}](?![\w])", text[w['end']:]):
            lead = lead[:-1]
        if new[-1] in SIGN and tail[:1] and tail[0] in A and not re.search(rf"(?<![\w])[{A}](?=\w)", text[:w['start']]):
            tail = tail[1:]
        done = lead + cased(core, new) + tail
        if log is not None:
            log[(key(old), new)] = log.get((key(old), new), 0) + 1
        out += [text[at:w['start']], done]
        at = w['end']
    return ''.join(out) + text[at:]


def unknown(core):
    """A word that is neither English nor a name the app knows how to spell."""
    low = MARKS.norm(core).strip("'")
    return (not MARKS.MARK.search(core) and not any(c in SIGN for c in core) and not MARKS.english(low) and low not in MARKS.PLAIN and low not in NAMES
            and low.replace("'", '') not in MARKS.PLAIN and "'" not in low[-3:-1] + ' ' and not MARKS.CONTRACTION.search(core))


def said(m):
    """The article as it is said before this name, small inside a sentence."""
    name = m['x']
    low = plain(name).lower().translate({ord(c): None for c in Q})
    if not (MARKS.MARK.search(name) or m['a'] in 'Aa' and m['s'] and name[0].isupper() or m['q'] == 'ʿ' or any(c in SIGN for c in name) or low in NAMES or low in MARKS.PLAIN or m['s'].lower() == 'l' and name[0].isupper()):
        return None
    if m['a'] in 'Uu' and not (name[0].isupper() and (MARKS.MARK.search(name) or low in NAMES)):
        return None                                            # un-Islamic; a recited line's own -un-nās
    sun = m['s'].lower() not in ('', 'l')
    if not fits(m['s'], name) and not (sun and name[0].isupper()) or m['a'] in 'Ee' and not name[0].isupper():
        return None
    back = m.string[max(0, m.start() - 60):m.start()]
    big = m['a'][0].isupper()
    if START.search(back) and m.start() == 0 or START.search(back) and big:
        big = True
    elif not OPENING.search(back):
        big = False
    return article(name, big) + m['q'] + name


# ---------------------------------------------------------------- the search text

_DROPPED = {0x2BB, 0x2BC, 0x2BE, 0x2BF}


class _Fold(dict):
    """`HadithFold.english` (iPhone/Hadith/Models/HadithFold.swift), a character at a time."""

    def __missing__(self, value):
        if value in _DROPPED:
            out = None
        else:
            out = chr(value)
            if 0xC0 <= value < 0x250 or 0x1E00 <= value < 0x1F00:
                first = unicodedata.normalize('NFD', out)[0]
                out = first if first.isascii() and first.isalpha() else out
            out = {'ı': 'i', 'Ł': 'L', 'ł': 'l', 'Ø': 'O', 'ø': 'o', 'Đ': 'D', 'đ': 'd', 'Ħ': 'H', 'ħ': 'h'}.get(out, out)
            if unicodedata.category(out)[0] in 'PSM':
                out = None
        self[value] = out
        return out


_FOLD = _Fold()


def fold(text):
    return text.translate(_FOLD).lower()


def search_text(narrator, text):
    """What the search reads for a hadith's English: its text, a line break, its narrator line."""
    return fold(f'{text}\n{narrator}')


# ---------------------------------------------------------------- the packs

# Bukhari's chapters quote ayahs, their dots and references typed many ways: '.. ." (V.2:238)', "('V.11 :114)", "(V. 2: 5)".
HEADING = [(re.compile(pattern), new) for pattern, new in (
    (r"(?<!\.)(?<!\. ) ?(?:\.\. \.|\. \.\.|\. \. \.)(?! ?\.)", "..."),
    (r"\(['’]?V ?[.-]? ?(\d+) ?: ?(?=\d)", r"(V.\1:"), (r"\(ﷺ\) pbuh\b", "(ﷺ)"), (r"\bnobody nobody\b", "nobody"),
    (r"nor Yagh?ūth nor Yaʿūq nor Naṣr'?", "nor Yaghūth nor Yaʿūq nor Nasr"),                         # the idol is nasr, the eagle; not naṣr, victory
)]


def heading(fields, shape=True):
    """The six texts of a chapter heading, as `hadith_english_marks.heading` takes them. An article is lowered by the
    word before it as it stands spelled, so a second pass can still find one: gone over until nothing changes."""
    for _ in range(4):
        out = _heading(fields, shape)
        if out == list(fields):
            break
        fields = out
    return out


def _heading(fields, shape):
    out = MARKS.heading(fields)
    for own in (1, 3, 5):
        if out[own]:
            arabic = ' '.join(fields[at] for at in (own - 1, 0, 2, 4) if fields[at])
            out[own] = spelled(arabic, out[own]).now
            for pattern, new in HEADING:
                out[own] = pattern.sub(new, out[own])
            if shape:
                out[own] = hadith_heading_shape.shaped(out[own])
    return out


def rows_done(job):
    rows, log, out = job, {}, []
    for arabic, narrator, text in rows:
        table = MARKS.index(arabic)
        a, b = spelled(arabic, narrator, log, table), spelled(arabic, text, log, table)
        out.append((a.now, b.now, moves(narrator, a), moves(text, b)))
    return out, log


def moves(old, t):
    """[places] when a word moved, else None."""
    places = t.places()
    return None if len(t.now.split()) == len(places) and places == list(range(len(places))) else places


def book(rows, workers=6):
    """`spelled` for a book, [(arabic, narrator, text)]: ([(narrator, text, places, places)], what changed)."""
    parts = [rows[at:at + 300] for at in range(0, len(rows), 300)]
    log, out = collections.Counter(), []
    if len(parts) < 3:
        for texts, changed in map(rows_done, parts):
            out += texts
            log.update(changed)
        return out, log
    with multiprocessing.get_context('fork').Pool(workers) as pool:
        for texts, changed in pool.imap(rows_done, parts):
            out += texts
            log.update(changed)
    return out, log


def _count(rows):
    spelled_, big, small = {}, collections.Counter(), collections.Counter()
    for arabic, *texts in rows:
        if not any(texts):
            continue
        table = MARKS.index(arabic)
        for text in texts:
            t = Text(text)
            for pattern, new in GLUE:
                t.sub(pattern, new)
            now = MARKS.marked(arabic, t.now, table=table) if t.now != text else text
            for w in MARKS.words_of(now, table):
                p = w['p']
                core = p.strip(Q)
                if len(core) < 2:
                    continue
                lead, tail = w['lead'] + p[:len(p) - len(p.lstrip(Q))], p[len(p.rstrip(Q)):] + w['trail']
                word = key((lead[-1:] if lead[-1:] in SIGN and lead else '') + core + (tail[:1] if tail[:1] in SIGN and tail else ''))
                low = MARKS.norm(core).strip("'")
                if not (MARKS.MARK.search(word) or 'ʿ' in word or 'ʾ' in word) and MARKS.english(low) and low not in MARKS.NAMES:
                    continue
                (big if core[0].isupper() else small)[low.replace("'", '')] += 1
                found = {}
                for k in MARKS.lkeys(core):
                    for us in table.get(k, {}):
                        cost, _, own = MARKS.align(MARKS.norm(core), us)
                        if cost <= .8 and found.get(own, 9) > cost:
                            found[own] = cost
                best = sorted(found, key=found.get)
                own = best[0] if best and (len(best) < 2 or found[best[1]] - found[best[0]] >= .1) else '~' if best else '-'
                spelled_.setdefault(word, collections.Counter())[own] += 1
    return spelled_, big, small


def counted():
    """Counts every spelling and what its own Arabic says it is."""
    jobs = [rows[at:at + 300] for _, _, rows in MARKS.packs() for at in range(0, len(rows), 300)]
    total, big, small = {}, collections.Counter(), collections.Counter()
    with multiprocessing.get_context('fork').Pool(6) as pool:
        for found, b, s in pool.imap_unordered(_count, jobs):
            for word, c in found.items():
                total.setdefault(word, collections.Counter()).update(c)
            big.update(b)
            small.update(s)
    return total, big, small


DOUBLE = re.compile(r'lll|^(sh|th|dh|kh)\1|^([b-df-hj-np-tv-zṣḍṭẓ])\2')


def learn(total, big, small):
    """Writes `hadith_english_names.json`: the spelling most of the Arabic gives each word, and which words are names."""
    out, names = {}, collections.Counter()
    for word, found in total.items():
        n, real = sum(found.values()), {k: v for k, v in found.items() if k not in '-~' and not DOUBLE.search(k)}
        low = MARKS.norm(word).strip("'").replace("'", '')
        own = HAND.get(word) or ''
        if real and not own and word not in KEEP:
            best = max(real, key=real.get)
            v, signs = real[best], MARKS.MARK.search(word) or 'ʿ' in word or 'ʾ' in word
            if re.search('[ūī]$', word) and best == word[:-1] + {'ū': 'u', 'ī': 'i'}[word[-1]]:
                continue                                                                        # innahū, as it is read
            if v >= .67 * sum(real.values()) and v >= (.25 if signs else .5) * n and (signs or not MARKS.english(MARKS.norm(word))):
                own = best
                if best != word:
                    out[word] = best
        if real:
            house = MARKS.norm(own or word).strip("'").replace("'", '')
            up, down = big[low], small[low]
            if up > 3 * down and not (MARKS.english(low) and not MARKS.MARK.search(own or word) and 'ʿ' not in (own or word)):
                names[house] += up
    names -= collections.Counter({word: 10 ** 6 for word in THINGS})
    TABLE.write_text(json.dumps({'spelled': dict(sorted(out.items())), 'names': sorted(names)}, ensure_ascii=False, indent=0) + '\n')
    return out, names


THINGS = """quran muslim muslims allah islam hajj umrah surah zakah salah salat sunnah ramadan shaban rajab shawwal safar muharram dhulhijjah dhulqadah jumadah fajr dhuhr
asr maghrib isha witr duha eid id fitr adha iman ihsan sahih hasan daif ansar muhajirun musnad sunan jami muwatta fath jihad kabah hijrah kitab bab ayah imam
shaykh qadi amir khalifah mawla rabb rahim malik hady ihram tawaf say talbiyah adhan iqamah khutbah wudu ghusl tayammum janabah qiblah masjid minbar tashahhud
takbir ruku sujud witr nafl fard sunan hadith hadiths ayat ahl bayt laylat yawm umm abu ibn banu bint abi""".split()


if __name__ == '__main__':
    if '--learn' in sys.argv:
        spelled_, names_ = learn(*counted())
        print(f'{len(spelled_):,} spellings, {len(names_):,} names')
    if '--show' in sys.argv:
        slug, number = sys.argv[-2:]
        for _, ids, rows in MARKS.packs(slug):
            for row in (r for i, r in zip(ids, rows) if i == int(number)):
                print(*row[1:], sep='\n')
                print(*(spelled(row[0], text).now for text in row[1:]), sep='\n')
