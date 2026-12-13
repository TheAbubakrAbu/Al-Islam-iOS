# -*- coding: utf-8 -*-
"""The English of what a chain writes where the narrator index has no name to give: someone the text
leaves unnamed ("رجل من بني أسد", "مولى لأم سلمة", "بعض أصحاب النبي ﷺ"), and a narrator written by a
name his page's title does not carry ("الزهري" on Ibn Shihab's page).

WHY (Abu, 2026-12-05: "A lot of hadiths dont have chains sitll espeically in English / Every arabic
chain should have english chain / Make sure they match too soemtimes they dont match"). The app's
English chain line (HadithChainDecoder.englishLine) was left out whenever one name of the chain had no
English, and 617 chains named someone only by a description. And a chain that wrote "الزهري" read
"Ibn Shihab" in English, 3,495 times: the same man, but not what the Arabic beside it says.

WHAT THIS MAKES: {key: English}, shipped as one more block of HadithChains.qpk
(build_hadith_chains.write_pack) and read by HadithIsnadEnglish.narrator:

    "<folded text>"          a narrator with no page, as the chain writes him
    "<id>|<folded text>"     a narrator with a page, written by a name its title does not carry

The folded text is build_hadith_chains.key on every word (HadithIsnadEnglish.fold in the app).

A description is read by a small grammar: who ("رجل" a man, "شيخ" a shaykh, "مولى" a mawla, "بعض" one
of), then what the text says of him ("من الأنصار" of the Ansar, "من بني تميم" of Banu Tamim, "من أهل
البصرة" of the people of Basra, "لأم سلمة" of Umm Salamah), names by arabic_translit. What the grammar
does not read is in WHOLE, written by hand; what neither covers is reported and gets no entry (the
app then says "an unnamed narrator").
"""
import re

import build_hadith_chains as hc

ARABIC = re.compile(r'[؀-ۿ]')
SALAWAT = ['صلي', 'الله', 'عليه', 'وسلم']


def fold(text):
    return ' '.join(k for k in (hc.key(w) for w in text.split()) if k)


# Who: the first word (or two) of the description.
HEADS = {
    'رجل': 'a man', 'رجلا': 'a man', 'الرجل': 'the man',
    'رجلان': 'two men', 'رجلين': 'two men', 'رجال': 'men', 'رجالا': 'men',
    'امراه': 'a woman', 'عجوز': 'an old woman',
    'شيخ': 'a shaykh', 'شيخا': 'a shaykh', 'الشيخ': 'the shaykh',
    'اشياخ': 'shaykhs', 'اشياخا': 'shaykhs', 'الاشياخ': 'the shaykhs', 'المشيخه': 'the shaykhs',
    'اعرابي': 'a Bedouin', 'اعرابيا': 'a Bedouin', 'الاعرابي': 'the Bedouin',
    'انسان': 'a person', 'ناس': 'some people', 'اناس': 'some people', 'اناسا': 'some people',
    'نفر': 'a group', 'نفرا': 'a group', 'عده': 'several', 'ثلاثه': 'three',
    'مولي': 'a mawla', 'ابن': 'a son', 'بنت': 'a daughter', 'اخ': 'a brother', 'اخت': 'a sister',
    'عم': 'a paternal uncle',
    'صهر': 'an in-law', 'صاحب': 'a companion', 'عمومه': 'paternal uncles',
    'عمومته': 'his paternal uncles', 'عمومتي': 'my paternal uncles',
    'مخبر': 'an informant', 'مخبرا': 'an informant', 'محدث': 'a transmitter of hadith',
    'غير واحد': 'more than one', 'ام ولد': 'an umm walad',
    'من': 'someone', 'عمن': 'someone', 'الثقه': 'the trustworthy one',
}

# A group named whole.
GROUPS = {
    'الانصار': 'the Ansar', 'المهاجرين': 'the Muhajirun', 'الصحابه': 'the Companions',
    'الاعراب': 'the Bedouins', 'العرب': 'the Arabs', 'القوم': 'the people', 'الحي': 'the tribe',
    'الوفد': 'the delegation', 'الفقهاء': 'the jurists', 'المشركين': 'the polytheists',
    'المشيخه': 'the shaykhs', 'المبايعات': 'those who gave the pledge',
    'قومه': 'his people', 'قومي': 'my people', 'اهله': 'his family', 'اهلي': 'my family',
    'اصحابه': 'his companions', 'اصحابنا': 'our companions', 'علمائهم': 'their scholars',
    'علمائنا': 'our scholars', 'نسائهم': 'their women', 'اخوانه': 'his brothers', 'اخوته': 'his brothers',
    'اخوتي': 'my brothers', 'اخواننا': 'our brothers', 'امهاته': 'his mothers', 'اشياخهم': 'their shaykhs',
    'اهل بيتي': 'my household', 'قريش': 'Quraysh', 'اصحاب بدر': 'those who were at Badr',
}
# A word a name or a group leans on.
LEANS = {
    'اصحاب': 'the companions of', 'ابناء': 'the sons of', 'ازواج': 'the wives of', 'نساء': 'the wives of',
    'بنات': 'the daughters of', 'اهل': 'the people of', 'ال': 'the family of', 'ولد': 'the descendants of',
    'موالي': 'the mawlas of', 'وفد': 'the delegation of', 'اشياخ': 'the shaykhs of',
}
PLACES = {
    'البصره': 'Basra', 'الكوفه': 'Kufa', 'المدينه': 'Madinah', 'مكه': 'Makkah', 'الشام': 'ash-Sham',
    'مصر': 'Egypt', 'حمص': 'Hims', 'دمشق': 'Damascus', 'واسط': 'Wasit', 'نجران': 'Najran',
    'قباء': "Quba'", 'الباديه': 'the desert', 'السواد': 'the Sawad',
    'العلم': 'knowledge', 'الفقه': 'understanding', 'الخير': 'goodness',
}
OF_HIS = {'له': 'of his', 'لي': 'of mine', 'لنا': 'of ours', 'لهم': 'of theirs', 'لها': 'of hers'}
# "عمة له", "جدة له": their letters are also "his uncle" and "his grandfather" (a relation, read by
# the app's own table), so these heads are read only before a word of OF_HIS.
BEFORE_OF_HIS = {'عمه': 'a paternal aunt', 'جده': 'a grandmother', 'خاله': 'a maternal aunt',
                 'جد': 'a grandfather', 'خال': 'a maternal uncle'}

# What the grammar does not read, by hand. Each was read in its narration (the reference beside it).
WHOLE = {
    'رجل اخر': 'another man', 'اخر': 'another', 'اخر منهم': 'another of them',
    'رجل سماه': 'a man he named', 'الثقه عنده': 'one he held trustworthy',
    'عمن حدثه': 'someone who narrated to him', 'من راي': 'someone who saw the Prophet ﷺ',     # Abu Dawud 1173
    'من هو خير مني': 'one who is better than me',
    'بعض من': 'someone', 'بعض من ارضي': 'someone I am pleased with', 'بعض من صلي': 'one of those who prayed',
    'بعض': 'someone', 'احد': 'someone', 'غير': 'more than one',                              # "غير، واحد" cut by a comma
    'حدثت': 'someone', 'اخبرت': 'someone', 'بلغنا': 'someone', 'حدثوني': 'some people',        # "I was told", "it reached us"
    'اصحاب': 'some companions', 'اصحاب النبي': 'the Companions of the Prophet ﷺ',
    'ال عروه': 'the family of Urwah', 'الحي': 'the tribe', 'اهل بيتي': 'my household',
    'اصحابنا': 'our companions', 'ابائهم': 'their fathers', 'كبراءهم': 'their elders',
    'جدتها': 'her grandmother', 'صاحبي': 'my companion', 'ابن عمه': 'his cousin',
    'ابيه او عمه': 'his father or his paternal uncle', 'ابيه او عن عمه': 'his father or his paternal uncle',
    'احدهما او': 'one of the two', 'احد ابني': 'one of the two sons', 'احد الوفد': 'one of the delegation',
    'احد ابني ام هانئ': "one of the two sons of Umm Hani'", 'ام المؤمنين': 'the Mother of the Believers',
    'كاتب المغيره': 'the scribe of al-Mughirah', 'كاتب المغيره بن شعبه': "the scribe of al-Mughirah ibn Shu'bah",
    'نسوه': 'some women', 'عم': 'a paternal uncle',
    'قائد السائب': "the guide of as-Sa'ib", 'رسول مروان': 'the messenger of Marwan',
    'خدم النبي': 'the servants of the Prophet ﷺ', 'مصدق النبي': 'the zakah collector of the Prophet ﷺ',
    'اخا رافع': "the brother of Rafi'", 'امراه ابن عمر': 'the wife of Ibn Umar',
    'ابن اخي جابر بن عبد الله': 'the nephew of Jabir ibn Abdullah',
    'ابن رافع بن خديج': "the son of Rafi' ibn Khadij",
    'مولي امراته ام عثمان': 'the mawla of his wife Umm Uthman',
    'مولي لرسول': 'a mawla of the Messenger of Allah ﷺ',                                     # Ahmad 17969
    'الرجل الاعور': 'the one-eyed man', 'رجل اسود': 'a black man',                            # Ahmad 19425
    'رجل يزيد': 'a man, Yazid', 'رجلوقال': 'a man',                                           # Ahmad 6735, Abu Dawud 2543
    'عمن صلي مع رسول الله': 'someone who prayed with the Messenger of Allah ﷺ',             # Abu Dawud 1239
    'شيخ بمكه': 'a shaykh in Makkah', 'رجل اظنه ابا خلف': 'a man, I think Abu Khalaf',
    'غير واحد منهم ايوب': 'more than one, among them Ayyub',
    'لفلان': 'so-and-so', 'اشياخ من': 'shaykhs',                                              # Abu Dawud 3535, Ahmad 21248
    'ولد المغيره بن شعبه': "a son of al-Mughirah ibn Shu'bah",                              # Ahmad 18053: "عن أبيه المغيرة" follows
    'عمه فلان بن عميله': 'his paternal uncle, so-and-so ibn Amilah',                        # Ahmad 18925
    'غير همام': 'someone other than Hammam',                                               # Ahmad 9207
}


def english_only(text):
    return bool(text) and not ARABIC.search(text)


def strip_salawat(keys, raws):
    out_k, out_r, i = [], [], 0
    while i < len(keys):
        if keys[i:i + 4] == SALAWAT:
            i += 4
            continue
        out_k.append(keys[i]); out_r.append(raws[i])
        i += 1
    return out_k, out_r


VOWELS = re.compile(r'[\u064B-\u0650]')
# A word as the shelf writes it with its vowels, by its folded letters: `build` fills it from the
# chains, so a name a row writes bare ("طلحة" in the Musnad) still reads "Talhah", not "Tlhah".
VOWELLED = {}


def vowelled(raws):
    return [raw if VOWELS.search(raw) else VOWELLED.get(hc.key(raw), raw) for raw in raws]


def name(keys, raws):
    """A person's or a tribe's name, the Prophet ﷺ by his. None when a word of it is written without
    its vowels and nowhere with them: its English would be a guess."""
    if keys == ['النبي']:
        return 'the Prophet ﷺ'
    if keys == ['رسول', 'الله']:
        return 'the Messenger of Allah ﷺ'
    if keys == ['محمد']:
        return 'Muhammad ﷺ'
    raws = vowelled(raws)
    if any(not VOWELS.search(raw) and len(hc.key(raw)) > 2 for raw in raws):
        return None
    text = hc.transliterate(' '.join(raws))
    return text if english_only(text) else None


def group(keys, raws, sons=False):
    """The people someone is one of: "الأنصار", "بني أسد", "أهل البصرة", "أصحاب النبي ﷺ", "جهينة"."""
    if not keys:
        return None
    whole = ' '.join(keys)
    if whole in GROUPS:
        return GROUPS[whole]
    head = keys[0]
    if head == 'بني' and len(keys) > 1:
        rest = name(keys[1:], raws[1:])
        return rest and ('the sons of ' if sons else 'Banu ') + rest
    if head in LEANS and len(keys) > 1:
        rest_key = ' '.join(keys[1:])
        if head == 'اهل' and rest_key in PLACES:
            return 'the people of ' + PLACES[rest_key]
        rest = group(keys[1:], raws[1:]) if keys[1] in LEANS or rest_key in GROUPS else name(keys[1:], raws[1:])
        if rest is None:
            return None
        lead = LEANS[head]
        if head == 'اصحاب' and rest.endswith('ﷺ'):
            lead = 'the Companions of'
        return f'{lead} {rest}'
    if whole in PLACES:
        return PLACES[whole]
    return name(keys, raws)


def drop_lam(raw):
    """"لِأُمِّ" -> "أُمِّ", "لِلزُّبَيْرِ" -> "الزُّبَيْرِ": the ل that joins a name to "a mawla of"."""
    rest = raw[1:]
    i = 0
    while i < len(rest) and hc.MARKS.match(rest[i]):
        i += 1
    rest = rest[i:]
    return ('ا' + rest) if rest.startswith('ل') and hc.key(raw).startswith('لل') else rest


def tails(keys, raws):
    """What follows the head, as English pieces; None when a word is not understood."""
    out, i = [], 0
    while i < len(keys):
        k = keys[i]
        nxt = next((x for x in range(i + 1, len(keys)) if keys[x] == 'من'), len(keys))
        if k == 'من' and i + 1 < len(keys):
            g = group(keys[i + 1:nxt], raws[i + 1:nxt])
            if g is None:
                return None
            out.append(('from ' if ' '.join(keys[i + 1:nxt]) in PLACES else 'of ') + g)
            i = nxt
        elif k == 'منهم':
            out.append('of them'); i += 1
        elif k in OF_HIS:
            out.append(OF_HIS[k]); i += 1
        elif k == 'يقال' and keys[i + 1:i + 2] == ['له'] and i + 2 < len(keys):
            called = name(keys[i + 2:], raws[i + 2:])
            if called is None:
                return None
            out.append('called ' + called); i = len(keys)
        elif k == 'يكني' and i + 1 < len(keys):
            called = name(keys[i + 1:], raws[i + 1:])
            if called is None:
                return None
            out.append('known as ' + called); i = len(keys)
        elif k.startswith('ل') and len(k) > 2:
            first = hc.key(drop_lam(raws[i]))
            g = group([first] + keys[i + 1:nxt], [drop_lam(raws[i])] + raws[i + 1:nxt])
            if g is None:
                return None
            out.append('of ' + g); i = nxt
        else:
            return None
    return out


def describe(text):
    """The English of an unnamed narrator's description; None when the grammar does not read it, ""
    when the text is no description at all (WHOLE says so)."""
    raws = [w for w in text.split() if hc.key(w)]
    keys = [hc.key(w) for w in raws]
    keys, raws = strip_salawat(keys, raws)
    whole = ' '.join(keys)
    if whole in WHOLE:
        return WHOLE[whole]
    if not keys:
        return None
    if len(keys) == 2 and keys[0] in BEFORE_OF_HIS and keys[1] in OF_HIS:
        return BEFORE_OF_HIS[keys[0]] + ' ' + OF_HIS[keys[1]]
    # "سمعته من ابن دينار": the name itself, with the word that brought it.
    if keys[0] == 'من' and len(keys) > 1 and keys[1] not in ('سمع', 'حدثه', 'راي', 'لا', 'شهد', 'صلي', 'هو'):
        return name(keys[1:], raws[1:])
    if keys[0] in ('بعض', 'احد') and len(keys) > 1:
        g = group(keys[1:], raws[1:], sons=keys[0] == 'بعض')
        return g and 'one of ' + g
    if keys[0] == 'فلان':
        if len(keys) == 1:
            return 'so-and-so'
        rest = name(keys[1:], raws[1:])
        # "فلان بن جارية": his father's name is known, his own is not.
        return rest and 'so-and-so ' + (('ibn ' + rest[4:]) if rest.startswith('Ibn ') else rest)
    if whole in GROUPS:
        return GROUPS[whole]
    if keys[0] in LEANS and len(keys) > 1 and keys[1] not in OF_HIS and keys[1] != 'من' and keys[0] != 'اشياخ':
        return group(keys, raws)
    head, used = None, 0
    for n in (2, 1):
        if ' '.join(keys[:n]) in HEADS:
            head, used = HEADS[' '.join(keys[:n])], n
            break
    if head is None:
        return None
    rest = tails(keys[used:], raws[used:])
    if rest is None:
        return None
    if not rest:
        return head
    # "ناس من الأنصار" is "some of the Ansar"; "عمومته من أصحاب النبي ﷺ" sets the second apart.
    if head == 'some people' and rest[0].startswith('of the '):
        return 'some ' + rest[0] + ''.join(', ' + r for r in rest[1:])
    first = ', ' if head.startswith(('his ', 'my ')) else ' '
    return head + first + rest[0] + ''.join(', ' + r for r in rest[1:])


# MARK: - A narrator written by another of his names

GENERIC = {'بن', 'ابن', 'ابو', 'بنت', 'ام', 'عبد', 'الله', 'مولي'}


def name_words(folded):
    out = set()
    for w in folded.split():
        if w in ('ابي', 'ابا'):
            w = 'ابو'
        if w.startswith('ال') and len(w) > 3 and w != 'الله':
            w = w[2:]
        out.add(w)
    return out


# Words no name holds: a form that carries one is a stretch of the chain the tagger took whole
# ("أبو كريب جميعا", "عبد الله صلى"), and gets no English of its own.
NOT_IN_A_NAME = {'قال', 'قالا', 'قالت', 'قالوا', 'حدثنا', 'حدثني', 'اخبرنا', 'اخبرني', 'عن', 'او', 'مع', 'مما',
                 'جميعا', 'صلي', 'ان', 'انا', 'له', 'عنه', 'وهو', 'هو', 'يعني', 'كذا', 'ثم', 'انه', 'سمعت', 'سمع',
                 'غزا', 'قسم', 'حديثين', 'احدهما', 'غيره', 'مولاهم', 'المعني'}
# A relation the chain may write before the name ("عن أبيه سبرة بن معبد"): no part of the name.
RELATION_FIRST = {'ابيه', 'اباه', 'ابوه', 'ابيها', 'اباها', 'ابيهما', 'ابيك', 'اباك', 'ابوك', 'امه', 'امها', 'امي',
                  'امهما', 'جده', 'جدي', 'جدته', 'جدتي', 'جدها', 'جدتها', 'عمه', 'عمي', 'عمها', 'عمته', 'عمتي', 'عميه',
                  'عماي', 'خاله', 'خالي', 'خالها', 'خالته', 'خالتي', 'اخيه', 'اخي', 'اخوه', 'اخيها', 'اخته', 'اختها',
                  'ابنه', 'ابني', 'ابنته', 'مولاه', 'مولاته', 'مولاتها', 'زوجها', 'زوجته', 'امراته', 'صاحبك', 'صاحبي',
                  'سيدي', 'ابائهم'}


# A relation standing alone, in the speaker's own voice or with the letter that joins it to its
# sentence ("قلت لأبي", "حدثتني والدتي", "عن مولاي"), and a word of the sentence the tagger took for
# him ("له", "عنه"): no form of anyone's name, so never a page's title and never an English of its
# own. Until 2026-12-13 ten people's pages were titled by one ("L'abi", "Khali", "Walidati").
# "أبيهأنه" is Abu Dawud 575's "أبيه أنه" with its space lost.
RELATION_ALONE = RELATION_FIRST | {'ابي', 'اختي', 'والدي', 'والده', 'والدتي', 'والدته', 'مولاي', 'مولاتي', 'عماي'}


def relation_alone(text):
    keys = [k for k in (hc.key(w) for w in text.split()) if k]
    if len(keys) != 1:
        return False
    k = keys[0]
    if k in RELATION_ALONE or k in ('له', 'عنه', 'انا'):
        return True
    if len(k) > 3 and k[0] in 'لوبف' and k[1:] in RELATION_ALONE:
        return True
    return any(k == relation + 'انه' for relation in RELATION_FIRST)


def other_name(written, title):
    """The written form shares no word with the page's title ("الزهري" on "ابن شهاب"'s page): a name
    of his own that the English must give as written. Not a case ending ("أنسا" for "أنس"), not a
    shorter or longer form of the title ("سفيان" on "سفيان بن عيينة"), not the title with a letter
    joined on ("لأنس"), not a relation ("أبيه"), and not a stretch of the chain taken for a name."""
    words = written.split()
    if not words or words[0] in RELATION_FIRST or any(w in NOT_IN_A_NAME for w in words):
        return False
    a, b = name_words(written), name_words(title)
    if not a or not b or a <= b or b <= a:
        return False
    if (a - GENERIC) & (b - GENERIC):
        return False
    # "لعبد الله" on Abdullah ibn Mas'ud's page: his name with the letter that joins it.
    if len(words[0]) > 3 and words[0][0] in 'لبوف':
        joined = name_words(written[1:])
        if joined <= b or b <= joined:
            return False
    # "أنسا", "وكيعا": the title's word with the alef of the accusative; "لأنس", "للزبير", "بعنبسة",
    # "وحجاج": with the letter that joins it to the sentence.
    bare = set()
    for w in a:
        bare.add(w[:-1] if w.endswith('ا') and len(w) > 3 else w)
        if len(w) > 3 and w[0] in 'لبوف':
            bare.add(w[1:])
            bare.update(name_words('ا' + w[1:]) if w.startswith('لل') else ())
    return not ((bare - GENERIC) & (b - GENERIC))


def plain_name(text):
    """A narrator's own name as the chain writes it: its letters, never the Prophet's ﷺ honorific
    (`name` gives "محمد" that, for "أصحاب محمد ﷺ")."""
    raws = vowelled(text.split())
    if any(not VOWELS.search(raw) and len(hc.key(raw)) > 2 for raw in raws):
        return None
    english = hc.transliterate(' '.join(raws))
    return english if english_only(english) else None


def description_of(text):
    """The English of a narrator the chain describes and does not name, when the words are a
    description beyond doubt: "رجل من بني أسد", "بعض أصحاب النبي ﷺ", "مولى لِأسامة بن زيد" (the ل with
    its kasra: "ابن لَهيعة" is a name). None for anything that may be a name."""
    raws = [w for w in text.split() if hc.key(w)]
    keys = [hc.key(w) for w in raws]
    if not keys:
        return None
    sure = keys[0] in ('رجل', 'رجلا', 'رجلين', 'رجلان', 'رجال', 'رجالا', 'امراه', 'شيخ', 'شيخا', 'بعض', 'ناس', 'اناس',
                       'نفر', 'نفرا', 'عده', 'اعرابي', 'اعرابيا', 'عجوز', 'انسان') or keys[:2] == ['غير', 'واحد']
    if len(keys) == 2 and keys[0] in BEFORE_OF_HIS and keys[1] in OF_HIS:
        sure = True
    if not sure and keys[0] in ('مولي', 'ابن', 'بنت', 'اخ', 'اخت', 'عم', 'صاحب') and len(keys) > 1:
        nxt = raws[1]
        sure = keys[1] in OF_HIS or (nxt[:1] == 'ل' and nxt[1:2] == '\u0650' and len(keys[1]) > 2)
    return describe(text) or None if sure else None


def build(books, narrators, static=frozenset()):
    """({key: English}, [(text, mentions, where)] the grammar could not read). `static`: the folded
    texts HadithIsnadEnglish already knows (its `relations` and `unnamed` tables)."""
    title = {e['id']: fold(e['name']) for e in narrators}
    english_of = {e['id']: e['english'] for e in narrators}
    table, unread, counted = {}, {}, {}
    candidates, mentions = {}, {}
    seen = {}
    for codes in books.values():
        for _, _, raw, chain in codes.values():
            for node, _, _ in hc.chain_nodes(chain):
                for word in hc.node_text(raw, node).split():
                    if VOWELS.search(word):
                        forms = seen.setdefault(hc.key(word), {})
                        forms[word] = forms.get(word, 0) + 1
    VOWELLED.clear()
    VOWELLED.update({k: max(forms, key=lambda w: (forms[w], w)) for k, forms in seen.items()})
    for slug, codes in books.items():
        for id_text, (_, _, raw, chain) in codes.items():
            for node, _, _ in hc.chain_nodes(chain):
                if node.pronoun:
                    continue
                text = hc.node_text(raw, node)
                key = fold(text)
                if not key:
                    continue
                if node.narrator:
                    if key in static or key in ('ابي', 'لابي'):
                        continue
                    described = WHOLE.get(key) or description_of(text)
                    if described:
                        table[key] = described          # "مولى لأسامة بن زيد", whoever sunnah.com says he is
                        continue
                    if relation_alone(text):
                        continue
                    nameless = not english_of.get(node.narrator)
                    if nameless or other_name(key, title.get(node.narrator, '')):
                        pair = f'{node.narrator}|{key}'
                        mentions[pair] = mentions.get(pair, 0) + 1
                        if pair not in candidates and key.split()[0] not in RELATION_FIRST \
                                and not any(w in NOT_IN_A_NAME for w in key.split()):
                            candidates[pair] = (plain_name(text), nameless)
                    continue
                if key in static or key == 'ابي' or key in table:
                    continue
                english = describe(text)
                if english:
                    table[key] = english
                elif english is None:
                    counted[key] = counted.get(key, 0) + 1
                    unread.setdefault(key, f'{slug}:{id_text}')
    # Another name of his counts when the chains write it more than once: a form met once is as
    # likely the tagger's slip as a name. A narrator whose page has no English takes every form.
    for pair, (english, nameless) in candidates.items():
        if english and (nameless or mentions[pair] >= 2):
            table[pair] = english
    return table, sorted(((k, counted[k], unread[k]) for k in unread), key=lambda x: (-x[1], x[0]))


def swift_static(root):
    """The folded texts HadithIsnadEnglish's own tables give an English: nothing to add for them."""
    swift = (root / 'iPhone/Hadith/Models/HadithChains.swift').read_text(encoding='utf-8')
    keys = set()
    for table in ('relations', 'unnamed'):
        found = re.search(r'private static let %s: \[String: String\] = \[(.*?)\n    \]' % table, swift, re.S)
        keys.update(re.findall(r'"([^"]*)":\s*"[^"]*"', found.group(1)))
    return keys
