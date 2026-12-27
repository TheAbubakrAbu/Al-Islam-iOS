#!/usr/bin/env python3
"""Writes the marked transliteration (Docs/Product/Transliteration Design.md) into the data packs.

Run through Scripts/transliteration_marks.py --packs. Every step reads the pack the way the app does, changes
only the fields named here, writes it back in the same container and reads it again. Running it a second time
changes nothing. Ids, slugs, tags, keywords, aliases, published translations and the English of a hadith are never
touched, and its Arabic only gains the vowels its edition left out (Scripts/hadith_vowels.py).
"""
import collections
import itertools
import json
import lzma
import pathlib
import re
import struct
import sys
import unicodedata
import zlib

HERE = pathlib.Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import arabic_marks as AR  # noqa: E402
import arabic_translit as ARABIC  # noqa: E402
import arabic_translit_marks as NAMES  # noqa: E402
import build_solidpacks  # noqa: E402
import compress_shipped as SHIPPED  # noqa: E402
import hadith_english_signs as SIGNS  # noqa: E402
import hadith_english_names as ENGLISH  # noqa: E402
import hadith_vowels as VOWELS  # noqa: E402
import hisn_quran_words as QUOTED  # noqa: E402
import reblock_packs as PACKS  # noqa: E402
import teaching_sukoon as SUKOON  # noqa: E402
import transliteration_marks as M  # noqa: E402

ROOT = HERE.parent
DATA = ROOT / 'Resources/Data'

SURAHS = '''Al-Fātiḥah, Al-Baqarah, Āli ʿImrān, An-Nisāʾ, Al-Māʾidah, Al-Anʿām, Al-Aʿrāf, Al-Anfāl, At-Tawbah, Yūnus,
Hūd, Yūsuf, Ar-Raʿd, Ibrāhīm, Al-Ḥijr, An-Naḥl, Al-Isrāʾ, Al-Kahf, Maryam, Ṭā-Hā, Al-Anbiyāʾ, Al-Ḥajj, Al-Muʾminūn,
An-Nūr, Al-Furqān, Ash-Shuʿarāʾ, An-Naml, Al-Qaṣaṣ, Al-ʿAnkabūt, Ar-Rūm, Luqmān, As-Sajdah, Al-Aḥzāb, Sabaʾ, Fāṭir,
Yā-Sīn, Aṣ-Ṣāffāt, Ṣād, Az-Zumar, Ghāfir, Fuṣṣilat, Ash-Shūrā, Az-Zukhruf, Ad-Dukhān, Al-Jāthiyah, Al-Aḥqāf, Muḥammad,
Al-Fatḥ, Al-Ḥujurāt, Qāf, Adh-Dhāriyāt, Aṭ-Ṭūr, An-Najm, Al-Qamar, Ar-Raḥmān, Al-Wāqiʿah, Al-Ḥadīd, Al-Mujādilah,
Al-Ḥashr, Al-Mumtaḥanah, Aṣ-Ṣaff, Al-Jumuʿah, Al-Munāfiqūn, At-Taghābun, Aṭ-Ṭalāq, At-Taḥrīm, Al-Mulk, Al-Qalam,
Al-Ḥāqqah, Al-Maʿārij, Nūḥ, Al-Jinn, Al-Muzzammil, Al-Muddaththir, Al-Qiyāmah, Al-Insān, Al-Mursalāt, An-Nabaʾ,
An-Nāziʿāt, ʿAbasa, At-Takwīr, Al-Infiṭār, Al-Muṭaffifīn, Al-Inshiqāq, Al-Burūj, Aṭ-Ṭāriq, Al-Aʿlā, Al-Ghāshiyah,
Al-Fajr, Al-Balad, Ash-Shams, Al-Layl, Aḍ-Ḍuḥā, Ash-Sharḥ, At-Tīn, Al-ʿAlaq, Al-Qadr, Al-Bayyinah, Az-Zalzalah,
Al-ʿĀdiyāt, Al-Qāriʿah, At-Takāthur, Al-ʿAṣr, Al-Humazah, Al-Fīl, Quraysh, Al-Māʿūn, Al-Kawthar, Al-Kāfirūn, An-Naṣr,
Al-Masad, Al-Ikhlāṣ, Al-Falaq, An-Nās'''.replace('\n', ' ').split(', ')
assert len(SURAHS) == 114

# The pack's English line for the surahs whose "meaning" is the name itself.
SURAH_ENGLISH = {20: 'Ṭā-Hā', 31: 'Luqmān', 36: 'Yā-Sīn', 38: 'The Letter “Ṣād”', 47: 'Muḥammad', 50: 'The Letter “Qāf”'}

# Surahs whose Arabic name the source gave a hamza it does not have, or left a letter short of its vowel.
SURAH_ARABIC = {82: 'الِانفِطَار', 84: 'الِانشِقَاق', 88: 'الغَاشِيَة'}

ALLAH = '''Ar-Raḥmān, Ar-Raḥīm, Al-Malik, Al-Quddūs, As-Salām, Al-Muʾmin, Al-Muhaymin, Al-ʿAzīz, Al-Jabbār,
Al-Mutakabbir, Al-Khāliq, Al-Bāriʾ, Al-Muṣawwir, Al-Ghaffār, Al-Qahhār, Al-Wahhāb, Ar-Razzāq, Al-Fattāḥ, Al-ʿAlīm,
Al-Qābiḍ, Al-Bāsiṭ, Al-Khāfiḍ, Ar-Rāfiʿ, Al-Muʿizz, Al-Mudhill, As-Samīʿ, Al-Baṣīr, Al-Ḥakam, Al-ʿAdl, Al-Laṭīf,
Al-Khabīr, Al-Ḥalīm, Al-ʿAẓīm, Al-Ghafūr, Ash-Shakūr, Al-ʿAliyy, Al-Kabīr, Al-Ḥafīẓ, Al-Muqīt, Al-Ḥasīb, Al-Jalīl,
Al-Karīm, Ar-Raqīb, Al-Mujīb, Al-Wāsiʿ, Al-Ḥakīm, Al-Wadūd, Al-Majīd, Al-Bāʿith, Ash-Shahīd, Al-Ḥaqq, Al-Wakīl,
Al-Qawiyy, Al-Matīn, Al-Waliyy, Al-Ḥamīd, Al-Muḥṣī, Al-Mubdiʾ, Al-Muʿīd, Al-Muḥyī, Al-Mumīt, Al-Ḥayy, Al-Qayyūm,
Al-Wājid, Al-Mājid, Al-Wāḥid, Al-Aḥad, Aṣ-Ṣamad, Al-Qādir, Al-Muqtadir, Al-Muqaddim, Al-Muʾakhkhir, Al-Awwal, Al-Ākhir,
Aẓ-Ẓāhir, Al-Bāṭin, Al-Wālī, Al-Mutaʿālī, Al-Barr, At-Tawwāb, Al-Muntaqim, Al-ʿAfuww, Ar-Raʾūf, Mālik al-Mulk,
Dhul-Jalāli wa-l-Ikrām, Al-Muqsiṭ, Al-Jāmiʿ, Al-Ghaniyy, Al-Mughnī, Al-Māniʿ, Aḍ-Ḍārr, An-Nāfiʿ, An-Nūr, Al-Hādī,
Al-Badīʿ, Al-Bāqī, Al-Wārith, Ar-Rashīd, Aṣ-Ṣabūr'''.replace('\n', ' ').split(', ')
assert len(ALLAH) == 99
NAME = {i + 1: n for i, n in enumerate(ALLAH)}
# At-Tawwāb, printed with one of its two shaddahs.
NAME_ARABIC = {'التَّوَاب': 'التَّوَّاب'}


# ------------------------------------------------------------------------------------------ containers

def read_json(path):
    data = path.read_bytes()
    return json.loads(lzma.decompress(data) if path.suffix == '.xz' else zlib.decompress(data, -15))


def write_json(path, value, preset=None):
    raw = json.dumps(value, ensure_ascii=False, separators=(',', ':')).encode('utf-8')
    if path.suffix == '.xz':
        blob = lzma.compress(raw, format=lzma.FORMAT_XZ, check=lzma.CHECK_CRC32,
                             filters=[{'id': lzma.FILTER_LZMA2, 'preset': 9 | lzma.PRESET_EXTREME}])
    else:
        packer = zlib.compressobj(9, zlib.DEFLATED, -15)
        blob = packer.compress(raw) + packer.flush()
    path.write_bytes(blob)


class Step:
    """One pack: `change(value, note)` edits it in place; `note(old, new)` returns new and remembers it."""

    def __init__(self, path):
        self.path, self.changes = DATA / path, []

    def note(self, old, new):
        if old != new:
            self.changes.append((old, new))
        return new

    def json(self, change, write):
        value = read_json(self.path)
        change(value, self.note)
        if self.changes and write:
            write_json(self.path, value)
            assert read_json(self.path) == value
        return self


# What a source pack misspells and no word list can put right: its own accents (Hârût), a name with two Arabic
# words behind it (Nasr the idol, Naṣr the victory), and plain slips in its English. By file, whole words only.
CORRECTED = {
    'QuranTopics': {
        'Hârût and Mârût': 'Hārūt and Mārūt', 'Luqmân': 'Luqmān', 'Mâlik': 'Mālik', 'Sâmiri': 'As-Sāmirī', 'Tabûk': 'Tabūk',
        "wuḍû'": 'wuḍūʾ', "ilâ'": 'īlāʾ', 'Ramaḍân': 'Ramaḍān', 'shafâ’ah': 'shafāʿah', 'li’ân': 'liʿān', 'Lât': 'al-Lāt', 'ʿUzzā, and Manât': 'al-ʿUzzā, and Manāt',
        'Suwâ’, Yaghûth, Ya’ûq, and Naṣr': 'Suwāʿ, Yaghūth, Yaʿūq, and Nasr', 'Naṣr (نَسر)': 'Nasr (نَسر)', 'Naṣr (نسر)': 'Nasr (نسر)',
        'Yaʿūq, and Naṣr': 'Yaʿūq, and Nasr', 'Hunain': 'Ḥunayn', 'Zaqqûm': 'az-Zaqqūm',
        'Ḥamrâ Al-Asad': 'Ḥamrāʾ al-Asad', 'ẓihâr': 'ẓihār', 'Ṣâliḥ': 'Ṣāliḥ', 'An-Naḍîr': 'an-Naḍīr', 'Ḥudaibiyah': 'al-Ḥudaybiyah',
        'Battle of Ḥunain': 'Battle of Ḥunayn', 'Aad': 'ʿĀd', 'Al-Jahiliyah': 'Al-Jāhiliyyah', 'Firdous': 'Firdaws', 'Zaqqum': 'Zaqqūm',
        'Tubba': 'Tubbaʿ', 'Ayub': 'Ayyūb', 'Medinah': 'Madinah', 'Balqis': 'Bilqīs', "Hur'in": 'Ḥūr ʿīn', 'Muhammed': 'Muḥammad', 'Muhammd': 'Muḥammad',
        "Muhammed's": "Muḥammad's",
        'Issac': 'Isaac', 'worhsip': 'worship', 'altough': 'although', 'explictly': 'explicitly', 'relgions': 'religions', 'Apostacy': 'Apostasy',
        'Weaponary': 'Weaponry', 'weaponary': 'weaponry', 'repentence': 'repentance', 'aquire': 'acquire', 'aquisition only though': 'acquisition only through',
        'loathesome': 'loathsome', 'sufficent': 'sufficient', 'eventhing': 'everything', 'refrences': 'references', 'Relegious': 'Religious',
        'Encourging': 'Encouraging', 'Interpertations': 'Interpretations', 'ettiquette': 'etiquette', 'Minster’s': 'Minister’s', 'Despreate': 'Desperate',
        'Backbit': 'Backbiting', 'the the': 'the', 'Ancient egypt': 'Ancient Egypt', "childrens' hair": "children's hair", 'made of water ?': 'made of water?',
    },
    'AyahThemes': {
        'Khizer': 'al-Khiḍr', 'treaty of Hudeybiyah': 'treaty of al-Ḥudaybiyah', 'Treaty of Hudeybiyah': 'Treaty of al-Ḥudaybiyah', 'Saleh': 'Ṣāliḥ',
        "Saleh's": "Ṣāliḥ's", 'Mubahla': 'Mubāhalah', 'Khayber': 'Khaybar', 'Qureysh': 'Quraysh', 'Ayub': 'Ayyūb', "Ayub's": "Ayyūb's", 'Azra': 'Ezra',
        'Layan': 'Liʿān', 'AL-Quran': 'Al-Quran', 'divided amon yourselves': 'divided among yourselves', 'inspite': 'in spite',
        'Qiblah durin': 'Qiblah during', 'True Religio': 'True Religion', 'give charit': 'give charity',
        'and and extra prayer': 'and an extra prayer', 'and and admonition': 'and an admonition', 'and and angel': 'and an angel', 'with them ?': 'with them?',
        'heavens , earth': 'heavens, earth', 'the believers , a day': 'the believers, a day',
    },
    'ThematicTopics': {
        'Ayub': 'Ayyūb', 'Tama and Shuh': 'Ṭamaʿ and Shuḥḥ', 'Infāq fi sabilillah': 'Infāq fī sabīli llāh', 'Nahi anil Munkar': 'Nahy ʿan al-Munkar',
        'Amr bil Maʿrūf': 'Amr bi-l-Maʿrūf', 'Amrad al-Qulub': 'Amrāḍ al-Qulūb', 'Khatm ala al-Qulub': 'Khatm ʿalā al-Qulūb', 'Khalilullah': 'Khalīlullāh',
        'Tawrat': 'Tawrāh', 'Qurbani': 'Qurbānī', 'Iftār': 'Ifṭār',
    },
    'HadithTopics': {'FãTihat': 'Fātiḥat', 'As-Sila': 'Aṣ-Ṣilah', 'Mutafāḥish': 'Mutafaḥḥish', 'Mutafahish': 'Mutafaḥḥish',
                     'Prophet (ﷺ) ?': 'Prophet (ﷺ)?'},
    'QiraatVariants': {
        'as-sabiqūn': 'as-sābiqūn', 'ʿĀzar': 'Āzar', 'ruṭabān': 'ruṭaban', 'Isḥaq': 'Isḥāq', "ḥamalat'hu": 'ḥamalathu', 'stengthen': 'strengthen', 'intrasitive': 'intransitive',
        'interlocuters': 'interlocutors', 'readings convery': 'readings convey', 'is denotes': 'denotes', 'There are so many’”': 'There are so many”',
        'there are so many’”': 'there are so many”', '“‘it saddens': '“it saddens',
        'al-malā’ikah': 'al-malāʾikah',
    },
    'HisnDuas': {'wa-kābati': 'wa-kaʾābati', 'kābati': 'kaʾābati'},
}


def corrected(name, by=M.mark):
    """`by`, then this file's own corrections, in composed letters (a source may split ṣ into s and its dot)."""
    table = CORRECTED[name]
    words = re.compile(r"(?<![\w‘’'])(?:%s)(?![\w]|['’]\w)" % '|'.join(re.escape(old) for old in sorted(table, key=len, reverse=True)))

    def fix(text):
        text = re.sub('[A-Za-z][\u0300-\u036f]+', lambda match: unicodedata.normalize('NFC', match.group(0)), text)
        return words.sub(lambda match: table[match.group(0)], by(text))
    return fix


def plainly(old, new):
    """The `note` of a builder that is making the pack: nothing to remember."""
    return new


def marked(note, holder, *keys, by=M.mark):
    for key in keys:
        if isinstance(holder[key] if isinstance(holder, list) else holder.get(key), str) and holder[key]:
            holder[key] = note(holder[key], by(holder[key]))


# ------------------------------------------------------------------------------------------ duas

# Book titles the source glues with the case ending (Fatḥul-Bārī), written as every other title is.
GLUED = re.compile(r"(?<![\wʿʾ])([\wʿʾ]{3,})u([lrnszdtṣṭḍẓ]|sh|dh|th)-(?=[\wʿʾ])")
KEPT_GLUED = ('dhu', 'ulu', 'hamzat', 'ʿabd', 'abd')


def titles_apart(text):
    def apart(match):
        stem, letter = match.group(1), match.group(2)
        if (stem + 'u').lower().startswith(('dhu', 'ulu', 'hamzat')) or stem.lower() in ('dh', 'ul'):
            return match.group(0)
        return f'{stem} a{letter}-'
    return GLUED.sub(apart, text)


REFERENCE = [('Abdul-Azlz', 'Abdul-Aziz'), ('TuHfatul-Akhydr', 'TuHfatul-Akhyaar'), ('Ath-Thahabi', 'Adh-Dhahabi'),
             ('Aal-Imraan', 'Āli ʿImrān'), ("'Aayaat", 'Āyāt'), ('li-Ahdaith Ar-Rasool', 'li-Aḥādīth ar-Rasūl'), ('Said bin ManSoor', 'Saʿīd bin Manṣūr'),
             ("'Amalul-Yawm", '‘Amal al-Yawm'), ('Amalul-Yawm', '‘Amal al-Yawm')]


def reference(text):
    for old, new in REFERENCE:
        text = text.replace(old, new)
    return M.mark(titles_apart(M.mark(text)))


# Hisn al-Muslim: Latin whose joins the general rules cannot read, by what it is, and vowels its print has wrong.
HISN_LATIN = {
    "As-Salaamu ʿalaykum": "as-Salāmu ʿalaykum", "the Torah and the Injeel": "the Torah and the Injīl", "And upon you .": "And upon you.",
    "ahlad-diyāri minal-muʾminīna wa-l-muslimīn, wa inna in shāʾ Allāhu bikum": "ahla d-diyāri mina l-muʾminīna wa-l-muslimīn, wa-innā in shāʾa llāhu bikum",
    "[wa-yarḥamullahul-mustaqdimīna minnā": "[wa-yarḥamu llāhu l-mustaqdimīna minnā",
    "nasʾalullaha lana wa lakumul-ʿāfiyah": "nasʾalu llāha lanā wa-lakumu l-ʿāfiyah",
    "[Allahumma minka wa lak]": "[Allāhumma minka wa-lak]",
    "Amsaynā ʿalā fiṭratil-Islam": "Amsaynā ʿalā fiṭrati l-islām",
    "Hayya 'alas-Salāh": "Ḥayya ʿalā ṣ-ṣalāh", "Hayya 'alal-Falāh": "Ḥayya ʿalā l-falāḥ",
    "Jibraīl, Mīkaīl and Israfīl": "Jibrāʾīl, Mīkāʾīl and Isrāfīl",
    "Lā ḥawla wa lā quwwata 'illā billāh": "Lā ḥawla wa-lā quwwata illā bi-llāh",
    "fī ṣ-ṣafar": "fī s-safar", "waʿthāʾi ṣ-ṣafar": "waʿthāʾi s-safar", "ʿalāniyyatahu": "ʿalāniyatahu",
    "Allahs Messenger": "Allah's Messenger", "Allahs protection": "Allah's protection",
}
# Its Arabic: marks the print has on the wrong letter, doubled or left out, and three words with a letter missing
# (tawakkalnā, wa-asʾaluka, wa-aʿūdhu). Every one was settled by the same dua in the app's hadith books, or by its
# own Latin line (2026-12-23). Everywhere first, then by the dua's number. Matched whatever order the marks are in.
HISN_ARABIC = {
    "أِوْ": "أَوْ", "قَضَاؤكَ": "قَضَاؤُكَ", "وَعلَى": "وَعَلَى", "وَلَكُمْ العَافِيَة": "وَلَكُمُ العَافِيَة",
    "السَّموَاتِ": "السَّمَوَاتِ", "إِلهَ": "إِلَهَ", "إِلهِي": "إِلَهِي", "أَللَّهُمَّ": "اللَّهُمَّ", "اللَّهمَّ": "اللَّهُمَّ",
    "مُحمَّد": "مُحَمَّد", "مُحَمّدًا": "مُحَمَّدًا", "النَّبيُّ": "النَّبِيُّ", "النَّبيَّ": "النَّبِيَّ", "وَهوَ": "وَهُوَ", "وِمنْ": "وَمِنْ",
    "قَيّومُ": "قَيُّومُ", "القَيّوُمُ": "القَيُّومُ", "إِنَّي": "إِنِّي", "بِأَنَّي": "بِأَنِّي", "يَكنْ": "يَكُنْ", "كَبِيرَا": "كَبِيرًا",
    "كَثِيرَا": "كَثِيرًا", "أَصِيلَا": "أَصِيلًا", "رَبَّاً": "رَبًّا", "دِينَاً": "دِينًا", "حَنِيفَاً": "حَنِيفًا", "زَوْجَاً": "زَوْجًا",
    "جِدَّاً": "جِدًّا", " وَ ": " وَ", " ,": "،", ", ": "، ", " )": ")",
}
HISN_ARABIC_AT = {
    '1': {"وَإلِيه": "وَإِلَيْهِ"}, '2': {"اغْفرْ": "اغْفِرْ"}, '3': {"وَرَدّ عَليّ": "وَرَدَّ عَلَيَّ"}, '17': {"أَُظْلَم": "أُظْلَم"},
    '10': {"الْخُبْثِ": "الْخُبُثِ"}, '18': {"تَوَكّلْن ": "تَوَكَّلْنَا "}, '148': {"يَشْفِيك": "يَشْفِيَك"},
    '19': {"بَصَرِيِ": "بَصَرِي", "يَمِينيِ": "يَمِينِي", "خَلْفيِ": "خَلْفِي", "وَمْن": "وَمِنْ", "وَعظِّمْ": "وَعَظِّمْ", "اجِعَلْ": "اجْعَلْ",
           "نُورَا": "نُورًا", "عَلَى نُورًا": "عَلَى نُورٍ"},
    '30': {"تَحْكمُ": "تَحْكُمُ"},
    '32': {"الْجَنَّةُحَق": "الْجَنَّةُ حَق", "السَّاعَةُحَق": "السَّاعَةُ حَق", "النَّبِيّونَ": "النَّبِيُّونَ", "وَمحَمَّدٌ": "وَمُحَمَّدٌ",
           "[أَنْتَ إِلَهِي لَا إِلَهَ إِلَّا أَنْت": "[أَنْتَ إِلَهِي لَا إِلَهَ إِلَّا أَنْت]", "أَنْت]]": "أَنْت]", " ]": "]"},
    '35': {"قُدّْوس": "قُدُّوس"}, '44': {"أَحْسنُ": "أَحْسَنُ"}, '46': {"وَعَلَانِيَّتَهُ": "وَعَلَانِيَتَهُ"}, '47': {"وَبِمعَافَاتِكَ": "وَبِمُعَافَاتِكَ"},
    '53': {"بَارِكْتَ": "بَارَكْتَ"}, '54': {"بَارِكْتَ": "بَارَكْتَ"}, '56': {"، أَعُوذُ بِكَ مِنْ فِتْنَةِ المَحْيَا": "، وَأَعُوذُ بِكَ مِنْ فِتْنَةِ المَحْيَا"},
    '62': {"بِعِلْمِكَ الغَيْبِ": "بِعِلْمِكَ الغَيْبَ", "، أَسْأَلُكَ نَعِيمًا": "، وَأَسْأَلُكَ نَعِيمًا", "بًرْدَ": "بَرْدَ", "مُضلَّة": "مُضِلَّة"},
    '63': {"الرَّحِّيم": "الرَّحِيم"}, '64': {"لَكَ الْحَمْدُ": "لَكَ الْحَمْدَ"}, '78': {"النِّشُور": "النُّشُور"},
    '80': {"أَُشْهِدُك": "أُشْهِدُك", "وَمَلَائِكَتِك": "وَمَلَائِكَتَك", "وَأَنَّ ُ ": "وَأَنَّ "}, '84': {"وَأهْلِي": "وَأَهْلِي"},
    '88': {"بِرَحْمَتِكِ": "بِرَحْمَتِكَ"}, '107': {"وَمُنَزِّلَ": "وَمُنْزِلَ"}, '111': {"وَأَلْجَاْتُ": "وَأَلْجَأْتُ"}, '112': {"بَيْنَهمَا": "بَيْنَهُمَا"},
    '113': {"يَحْضرُون": "يَحْضُرُون"}, '118': {"يَكْفرُك": "يَكْفُرُك"},
    '121': {"أَعْوذُ": "أَعُوذُ", "وَالعًجْزِ": "وَالعَجْزِ", "وَضَلْعِ": "وَضَلَعِ"}, '126': {"إِنَا ": "إِنَّا ", "شُرُورِهمْ": "شُرُورِهِمْ"},
    '154': {"وَإِنَا ": "وَإِنَّا ", "اْجُرْنِي": "أْجُرْنِي"}, '156': {"نَقّيْتَ": "نَقَّيْتَ"}, '167': {"اُرْسِلَتْ": "أُرْسِلَتْ"},
    '181': {"مُسْتَغْنىً": "مُسْتَغْنًى"}, '184': {"المَلَائِكَةِ": "المَلَائِكَةُ"}, '189': {"بِالَكُم": "بَالَكُم"},
    '199': {".(مَنْ": "(مَنْ", "وَالْاسْتِعَاذَةُ": "وَالِاسْتِعَاذَةُ"}, '214': {"صَعَدْنَا": "صَعِدْنَا"}, '226': {"وَتَقْرأُ": "وَتَقْرَأُ"},
    '233': {"وَالمُلْكُ": "وَالمُلْكَ"}, '236': {"وَكبَّرَهُ": "وَكَبَّرَهُ"}, '238': {"وَهَللَّهُ": "وَهَلَّلَهُ"}, '243': {"تَألَّمَ": "تَأَلَّمَ"},
    '247': {"فَاجرٌ": "فَاجِرٌ", "خَلقَ": "خَلَقَ"}, '248': {"مَرَّةٍ": "مَرَّةً"}, '263': {"اغْفِرِ لِي": "اغْفِرْ لِي"}, '265': {" ،و (": "، و("},
}


def replaced(note, item, table, *fields):
    for field in fields:
        if item.get(field):
            text = item[field]
            for old, new in table.items():
                text = text.replace(old, new)
            item[field] = note(item[field], text)


def any_order(text):
    """A pattern for Arabic text whose letters may carry the same marks in another order, and no other mark."""
    marks = '\u064b-\u0652\u0670'
    return re.compile(''.join(
        '(?:%s)(?![%s])' % ('|'.join(sorted(map(''.join, itertools.permutations(run)))), marks) if re.match(f'[{marks}]', run) else re.escape(run)
        for run in re.findall(f'[{marks}]+|[^{marks}]', text)))


def shadda_first(text):
    """The order arabic_marks.py writes a letter's marks in."""
    return re.sub('([\u064b-\u0650\u0670])\u0651', '\u0651\\1', text)


HISN_SPELLED = {number: [(any_order(old), shadda_first(new)) for old, new in table.items()] for number, table in [('*', HISN_ARABIC), *HISN_ARABIC_AT.items()]}


def dua_spelled(number, text):
    for old, new in HISN_SPELLED['*'] + HISN_SPELLED.get(number, []):
        text = old.sub(lambda _: new, text)
    return text


# The captions under the dua collections are drawn in the reader's language, so each is a key of the catalog, plain, letter for
# letter: the source's "tawHeed" and "Salaah" were found in no language and showed as they stand (2026-12-25).
HISN_CAPTIONS = {
    'Begin again with praise, tawHeed, and forgiveness.': 'Begin again with praise, tawhid, and forgiveness.',
    'Duas connected to wuDu, Salaah, tashahhud, and tasleem.': 'Duas connected to wudu, salah, tashahhud, and tasleem.',
    'Refuge from harm, evil, envy, and ShayTaan.': 'Refuge from harm, evil, envy, and Shaytan.',
    'Istighfaar, repentance, mercy, and a clean return.': 'Istighfar, repentance, mercy, and a clean return.',
}
# Slips of the source in its chapters' titles, and in the titles made from them.
HISN_LABELS = {'childen': 'children', 'Takbîr': 'Takbīr', 'Muzdalifa': 'Muzdalifah', '(or mean of transport)': '(or means of transport)',
               'that have been praised': 'that has been praised'}


def hisn_label(text):
    return re.sub('|'.join(rf'{re.escape(w)}(?!\w)' for w in HISN_LABELS), lambda m: HISN_LABELS[m[0]], text)


# Its English: names no rule can read, and slips of the print.
HISN_ENGLISH = [
    ("mu'adh-dhin", 'muʾadhdhin'), ("Mu'adh-dhin.", 'the muʾadhdhin,'), ("Mu'adh-dhin", 'muʾadhdhin'), ("'Iqamah", 'iqāmah'), ("- 'Athan.", '- adhān.'), ("ten 'Ayat (", 'ten āyāt ('),
    ('Recite the Ayat)', 'Recite the āyah)'), ('Fathul-Bari', 'Fatḥ al-Bārī'), ('See also Al-Albani', 'See also Al-Albānī'), ('of Salam (peace)', 'of salām (peace)'),
    ('Yarḥamukallāh', 'Yarḥamuka llāh'), ('praise-worthy', 'praiseworthy'), ('do not know. "', 'do not know."'), ('extoled', 'extolled'),
    # Opened and never closed, or closed and never opened.
    ('open before me the doors of Your mercy.$', 'open before me the doors of Your mercy.]'), ('to a straight path."$', 'to a straight path.'), ('recite the same again adding:)', 'recite the same again, adding:)'),
    ('reach me from wherever you are.$', 'reach me from wherever you are."'),
    ('(i.e. between each other).$', '(i.e. between each other)."'), ('more than seventy times in a day.$', 'more than seventy times in a day."'),
    ('to Him one hundred times a day.$', 'to Him one hundred times a day."'),
]
HISN_SPACED = re.compile(r'(?<=\S) +(?=[,;:.?!)\]](?! ?\.))')


def hisn_english(entry, text):
    """The book's English as the hadiths have theirs: its signs, its slips, and the names spelled as the app spells them."""
    text = HISN_SPACED.sub('', SIGNS.fixed('hisn_almuslim', text))
    for old, new in HISN_ENGLISH:
        if old.endswith('$'):
            text = text[:-len(old) + 1] + new if text.endswith(old[:-1]) else text
        else:
            text = text.replace(old, new)
    return ENGLISH.spelled(entry.get('typed') or entry.get('arabic') or '', text).now


def hisn(value, note):
    for shelf in value['categories'] + value['collections']:
        marked(note, shelf, 'arabic', by=AR.title)
    for shelf in value['collections']:
        shelf['subtitle'] = note(shelf['subtitle'], HISN_CAPTIONS.get(shelf['subtitle'], shelf['subtitle']))
    for shelf in value['categories']:
        shelf['label'] = note(shelf['label'], hisn_label(shelf['label']))
    for category in value['categories']:
        marked(note, category, 'label')
    quran = None
    for entry in value['entries']:
        if 'typed' in entry:
            # Its ayahs are the mushaf's already; what is left to vowel is the spelling its search reads.
            entry['typed'] = note(entry['typed'], AR.dua(entry['number'], entry['typed']))
        else:
            if entry.get('duaArabic'):
                entry['duaArabic'] = note(entry['duaArabic'], AR.dua(entry['number'], entry['arabic'], entry['duaArabic']))
            entry['arabic'] = note(entry['arabic'], AR.dua(entry['number'], entry['arabic']))
        entry['title'] = note(entry['title'], hisn_label(entry['title']))
        marked(note, entry, 'title', 'notes', 'benefits')
        marked(note, entry, 'reference', by=reference)
        marked(note, entry, 'transliteration', 'duaTransliteration', by=M.mark_label)
        replaced(note, entry, HISN_LATIN, 'transliteration', 'duaTransliteration', 'translation', 'reference')
        marked(note, entry, 'transliteration', 'duaTransliteration', by=corrected('HisnDuas', str))
        marked(note, entry, 'translation', 'duaTranslation', by=lambda text: hisn_english(entry, text))
        if 'typed' not in entry:
            marked(note, entry, 'arabic', 'duaArabic', by=lambda text: dua_spelled(entry['number'], text))
            if entry['id'] in QUOTED.QURAN:
                quran = quran or QUOTED.mushaf()
                before = entry['arabic']
                QUOTED.quote(entry, quran)
                note(before, entry['arabic'])
        if entry['number'] == '18':
            marked(note, entry, 'transliteration', by=lambda text: re.sub('tawakkaln$', 'tawakkalnā', text.strip()))


# Two lines whose Latin came from another source, or was misspelled.
DAILY = {
    'Rabbana aatina fid dunya Hasanatanw wa fil aakhirati Hasanatanw wa qina azaaban Naar':
        'Rabbanā ātinā fī d-dunyā ḥasanatan wa-fī l-ākhirati ḥasanatan wa-qinā ʿadhāba n-nār',
    'SubHaanaka Allahumma wa biHamdik, ash-hadu an la ilaaha illa ant, astaghfiruka wa atibu ilayk.':
        'Subḥānaka llāhumma wa-bi-ḥamdik, ashhadu an lā ilāha illā ant, astaghfiruka wa-atūbu ilayk.',
}


def daily(value, note):
    for entry in value['entries']:
        if entry.get('type') != 'name' and AR.unlisted(entry.get('ar') or ''):
            entry['ar'] = note(entry['ar'], AR.dua('', entry['ar']))
        target = str(entry.get('target', ''))
        if entry.get('type') == 'name' and target.startswith('names:'):
            name = NAME[int(target.split(':')[1])]
            entry['ar'] = note(entry['ar'], NAME_ARABIC.get(entry['ar'], entry['ar']))
            entry['tr'] = note(entry.get('tr', ''), name)
            if ':' in entry.get('short', ''):
                entry['short'] = note(entry['short'], name + entry['short'][entry['short'].index(':'):])
            continue
        marked(note, entry, 'short')
        marked(note, entry, 'tr', by=lambda t: DAILY.get(t) or M.mark_label(t))


# ------------------------------------------------------------------------------------------ articles and names

# Miracles: spellings the source page made up, by the word they stand for.
MIRACLE_WORDS = {
    'Kala': 'Qāla', 'Kaalat': 'Qālat', 'Kalat': 'Qālat', 'Fataknaahuma': 'Fataqnāhumā', 'Kuloob': 'Qulūb', 'Thikaal': 'Thiqāl',
    'Autaad': 'Awtād', 'Yakhasif': 'Yakhsif', 'Tamoor': 'Tamūr', 'TaSaddaa': 'Taṣaddaʿa', 'Sadaa': 'Ṣadʿ', 'SaDaa': 'Ṣadʿ',
    'NuTfa': 'Nuṭfah', 'Shefa': 'Shifāʾ', 'Alaqa': 'ʿAlaqah', 'MuDgha': 'Muḍghah', 'Kul shaye': 'Kull shayʾ', 'Akeem': 'ʿAqīm',
    'Dukhaan': 'Dukhān', 'Rabua': 'Rabwah', 'Yarbu': 'Yarbū', 'SaiHa': 'Ṣayḥah',
}
MIRACLE = re.compile(r"(?<![\w‘’'])(" + '|'.join(sorted(map(re.escape, MIRACLE_WORDS), key=len, reverse=True)) + r")(?![\w‘’'])")


# The four Arabic words the source left bare.
MIRACLE_ARABIC = [(' (قال) ', ' (قَالَ) '), (' ضامر ', ' ضَامِر '), (' تصدَّعَ"', ' تَصَدَّعَ"'), (' سقفا حافظا"', ' سَقْفًا حَافِظًا"')]


# Slips of the source's English, as the marks leave it.
MIRACLE_SLIPS = [
    ('in the Quran 1400 before', 'in the Quran 1400 years before'), ('1400 ears before', '1400 years before'), ('1400 nobody knew', '1400 years ago nobody knew'),
    ('!400 years', '1400 years'), ('recently whoever this was portrayed by the Quran 1400 before', 'recently, however this was portrayed in the Quran 1400 years before'),
    ('This was however recently, however', 'This was known recently, however'), ('ortrayed in the Quran', 'portrayed in the Quran'),
    ('knew which forms first bones or muscles however is was', 'knew which forms first, bones or muscles, however it was'),
    ('cannot breath ', 'cannot breathe '), ('turned-out', 'turned out'), ('figure-out', 'figure out'), ('every-time', 'every time'), ('everytime', 'every time'),
    ('can cave-in', 'can cave in'), ('than than', 'than'), ('know that this where', 'know that this is where'), ('confirm that brainstem, brain organ', 'confirm that the brainstem, the brain organ'),
    ('one third what the baby needs of nutrients', 'one third of the nutrients the baby needs'), ('combustible rocks is', 'combustible rock is'),
    ('Average cloud above', 'The average cloud above'), ('Average is million pounds', 'Average is a million pounds'), ('Able and Cain', 'Abel and Cain'),
    ('this method 4th century', 'this method in the 4th century'), ('In another verse it implied', 'In another verse it is implied'), ('there is 36 hours', 'there are 36 hours'),
    ('It was until the 19th century when the', 'It was not until the 19th century that the'), ('Dieties', 'Deities'), ('wasfirst', 'was first'),
    ('some oasis turned', 'some oases turned'), ('many oasis turned', 'many oases turned'), ('mistake; oasis can', 'mistake; an oasis can'), ('Ubar lied on', 'Ubar lay on'),
    # Al-Quran 26:132 to 134 is Hūd speaking, to ʿĀd.
    ('When ʿĀd addressed his people he', 'When Hūd addressed his people, ʿĀd, he'),
    ('Door locks is', 'Door locks are'), ('made a mistakes', 'made a mistake'), ('during 1st millennia', 'during the 1st millennium'), ('in The Quran', 'in the Quran'),
    ('acts in opposite to', 'acts opposite to'), ('the Dr. who discovered the benefits of fasting, was', 'the doctor who discovered the benefits of fasting was'),
    ('Nobel Prize For Medicine', 'Nobel Prize for Medicine'), ('knew that fats is', 'knew that fats are'), ('energy fats is', 'energy fats are'),
    ('"Damer ', '"Ḍāmir '), ('"Bina-e ', '"Bināʾ '), ('It-takhathat', 'Ittakhadhat'), ('It-takhatha', 'Ittakhadha'), ('fire whirls, tornado containing', 'fire whirls, tornadoes containing'),
    ('cannot causes', 'cannot cause'), ('less microbes leads', 'fewer microbes lead'), ('stole something from you can', 'stole something from you, you can'),
    ('They secret enzymes to break down solids and then suck it', 'They secrete enzymes to break down solids and then suck them'),
    ('how a human embryo looked like', 'what a human embryo looked like'), ('like a leach', 'like a leech'), ('looks likes', 'looks like'), ('about human embryo?', 'about the human embryo?'),
    ('about nitrogen cycle?', 'about the nitrogen cycle?'), ('about nutrient cycle?', 'about the nutrient cycle?'), ('this is nutrient cycle', 'this is the nutrient cycle'),
    ('were built Pharaohs', 'were built by Pharaohs'), ("Earth 's", "Earth's"), ('Quran earth has', 'Quran Earth has'), ('mistake; earth is', 'mistake; Earth is'),
    ('that earth has', 'that Earth has'), ('cosmic radiations called', 'cosmic radiation, called'), ('gets it nutrients', 'gets its nutrients'),
    ('colorful maintains', 'colorful mountains'), ("didn't do this mistake", "didn't make this mistake"), ('breaks down N2 atoms', 'breaks down N2 molecules'),
    ('whoever the Quran made', 'whoever wrote the Quran made'), ('the living form the dead', 'the living from the dead'),
    ('everything from which the land produces, man and what they could not see were also made of pairs', 'everything the land produces, man and what they could not see were also made in pairs'),
    ('from few centimeters', 'from a few centimeters'), ('an major', 'a major'), ('offsprings', 'offspring'), ('some rocks can store. ', 'some rocks can store water. '),
    ('at all. Few minutes', 'at all. A few minutes'), ('The first 380,000 years the', 'For the first 380,000 years the'), ('that swallows the entire house', 'that swallow an entire house'),
    ('at outer skin is damaged', 'at the outer skin are damaged'), ('every time it is roasted', 'every time they are roasted'), ('By the time for light to reach us', 'By the time that light reaches us'),
    ('sperms determine', 'the sperm determines'), ('that on large scale', 'that on a large scale'), ('Rienisch', 'Reinisch'), ('( قَالَتْ)', '(قَالَتْ)'),
]
# A heading the source ran into the sentence after it, a space before a closing quotation mark, a last stop left off.
MIRACLE_SHAPE = [(re.compile(r'(?<=[a-z.][.?"])(?=[A-Z])'), ' '), (re.compile('(?<=[\u0621-\u0652])"(?=[a-z])'), '" '), (re.compile('(?<=[\u0621-\u0652]) (?="[ ])'), ''),
                 (re.compile(r'(?<=before it was discovered)$'), '.')]


# Addresses that no longer open (2026-12-26): two misspelled Wikipedia pages, and four articles whose pages or whole sites are gone,
# read at the Internet Archive, where the quoted passage was checked to stand. Scripts/qa/source_links.py opens the articles' sources.
MOVED = {
    'https://en.wikipedia.org/wiki/Oil_(lamp)': 'https://en.wikipedia.org/wiki/Oil_lamp',
    'https://en.wikipedia.org/wiki/Messsengers_of_Islam': 'https://en.wikipedia.org/wiki/Prophets_and_messengers_in_Islam',
    'https://energycentral.com/news/effects-wind-speed-foraging-behavior-insect-pollinators':
        'https://web.archive.org/web/20211022105149/https://energycentral.com/news/effects-wind-speed-foraging-behavior-insect-pollinators',
    'http://healthland.time.com/2011/05/20/is-breast-milk-the-key-to-mother-baby-bonding/':
        'https://web.archive.org/web/20191216195712/http://healthland.time.com:80/2011/05/20/is-breast-milk-the-key-to-mother-baby-bonding/',
    'http://www.historyofkeys.com/locks-history/history-of-locks/':
        'https://web.archive.org/web/20200610032105/http://www.historyofkeys.com:80/locks-history/history-of-locks/',
    'https://consciousnourishment.org/2014/09/12/wow-you-can-literally-think-with-your-heart/':
        'https://web.archive.org/web/20200716234515/https://consciousnourishment.org/2014/09/12/wow-you-can-literally-think-with-your-heart/',
}


def miracle_english(text):
    for old, new in MIRACLE_SLIPS:
        text = re.sub(r'(?<![\wʿʾ])' * old[:1].isalpha() + re.escape(old) + r'(?![\wʿʾ])' * old[-1:].isalpha(), lambda _: new, text)
    for old, new in MIRACLE_SHAPE:
        text = old.sub(new, text)
    return text


def miracles(value, note):
    for article in value['articles']:
        marked(note, article, 'title')
        for at, block in enumerate(article['blocks']):
            if not isinstance(block.get('text'), str):
                continue
            if block.get('sourceUrl') in MOVED:
                block['sourceUrl'] = note(block['sourceUrl'], MOVED[block['sourceUrl']])
            if block.get('kind') == 'quote':
                block['text'] = note(block['text'], miracle_english(block['text']))
                continue
            text = MIRACLE.sub(lambda m: MIRACLE_WORDS[m.group(1)], block['text'])
            for old, new in MIRACLE_ARABIC:
                text = text.replace(old, new)
            new = M.mark(text)
            block['text'] = note(block['text'], miracle_english(bible_haman(article, at, new)))


def bible_haman(article, at, text):
    """The article on Hāmān opens with the Haman of the Bible, who is another man."""
    if article['slug'] == 'haman' and 'Bible' in text:
        text = re.sub(r"Hāmān(?=[^.]*\b(?:Bible|Persia|Esther)\b)", 'Haman', text)
    return text


def names_details(value, note):
    for number, entry in value['names'].items():
        marked(note, entry, 'explanation', 'living', by=lambda t: own_name(M.mark(t), int(number)))


def own_name(text, number):
    """The record's own name, spelled as the list spells it (Al-Mājid in its entry, not Al-Majīd)."""
    name = NAME[number]
    return M.mark(re.sub(rf"(?<![\wʿʾ]){re.escape(NAMES.plain(name))}(?![\wʿʾ])", name, text)) if NAMES.plain(name) != name else text


def names_pack(step, write):
    path = step.path
    data = path.read_bytes()
    (magic, version, eager_codec, block_codec, blocks, _r, _rc, units, offset, length, _raw, fingerprint, reserved) = \
        struct.unpack_from('<IHBBHHIIIIIQQ', data, 0)
    assert magic == PACKS.QPK_MAGIC and blocks == 0 and eager_codec == 2
    eager = lzma.decompress(data[offset:offset + length])
    cursor = PACKS.Cursor(bytearray(eager))
    out, records = bytearray(), []
    count = cursor.u32()
    out += struct.pack('<I', count)
    for _ in range(count):
        number = cursor.u32()
        fields = [cursor.string() for _ in range(5)]
        fields = [f.decode('utf-8') if isinstance(f, (bytes, bytearray)) else f for f in fields]
        others = [cursor.string() for _ in range(cursor.u32())]
        others = [f.decode('utf-8') if isinstance(f, (bytes, bytearray)) else f for f in others]
        fields[0] = step.note(fields[0], NAME_ARABIC.get(fields[0], fields[0]))
        fields[1] = step.note(fields[1], NAME[number])
        fields[2:] = [step.note(f, own_name(M.mark(f), number)) for f in fields[2:]]
        others = [step.note(o, M.mark_label(o)) for o in others]
        out += struct.pack('<I', number)
        for field in fields:
            out += PACKS.string_field(field.encode('utf-8'))
        out += struct.pack('<I', len(others))
        for other in others:
            out += PACKS.string_field(other.encode('utf-8'))
        records.append((number, *fields, others))
    assert cursor.remaining == 0
    if step.changes and write:
        blob = lzma.compress(bytes(out), format=lzma.FORMAT_XZ, preset=9)
        path.write_bytes(struct.pack('<IHBBHHIIIIIQQ', magic, version, eager_codec, block_codec, 0, 0, count, units, 48,
                                     len(blob), len(out), fingerprint, reserved) + blob)
    return records


def names_fallback(records, note, write):
    """The Watch and widget copy of the same records, in NamesOfAllahFallback.swift."""
    path = ROOT / 'iPhone/Islam/Names/NamesOfAllahFallback.swift'
    source = path.read_text()
    body = re.search(r'#"""\n(.*?)\n"""#', source, re.S)
    rows = json.loads(body.group(1))
    by_number = {r[0]: r for r in records}
    before = json.dumps(rows, ensure_ascii=False)
    for row in rows:
        _, name, transliteration, found, meaning, desc, others = by_number[row['number']]
        row.update(name=name, transliteration=transliteration, found=found, meaning=meaning, desc=desc, otherNames=others)
    after = json.dumps(rows, ensure_ascii=False, separators=(',', ':'))
    if json.dumps(rows, ensure_ascii=False) != before:
        note('NamesOfAllahFallback.swift', 'rewritten from the pack')
        if write:
            path.write_text(source[:body.start(1)] + after + source[body.end(1):])


# ------------------------------------------------------------------------------------------ Quran side tables

def ayah_themes(value, note):
    for rows in value['themes'].values():
        for row in rows:
            marked(note, row, 2, by=corrected('AyahThemes'))


def surah_sections(value, note):
    for surah in value.values():
        marked(note, surah, 'overview')
        for row in surah['sections']:
            marked(note, row, 2)
            row[3] = note(row[3], AR.DATA['sections'].get(row[3], row[3]))


def quran_topics(value, note):
    for topic in value['topics']:
        if topic.get('n'):
            name = corrected('QuranTopics')(topic['n'].replace('Ⱬ', 'Dh'))
            topic['n'] = note(topic['n'], 'Nasr' if topic.get('ar') in ('نسر', 'نَسر') else name)
        marked(note, topic, 'ar', by=AR.title)
        marked(note, topic, 'd', by=lambda text: AR.titles_in(corrected('QuranTopics')(text)))
        if topic.get('w') in MOVED:
            topic['w'] = note(topic['w'], MOVED[topic['w']])


def thematic_topics(value, note):
    for topic in value['topics']:
        marked(note, topic, 'name', 'category')
        marked(note, topic, 'description', by=lambda text: AR.titles_in(corrected('ThematicTopics')(text)))


def vocabulary(value, note):
    for word in value['words']:
        marked(note, word, 2)


# The qiraat table's own slips in a reading, by ayah: each was settled by the twenty riwayah texts of the app, or by the
# other half of the same row (2026-12-23). Matched on "Arabic | Latin", so one table holds both and a line that stands
# twice is told apart. Who reads what is not here: that is VARIANT_READER_ERRATA in build_qiraat_variants.py.
VARIANT_SPELLED = {
    '2:83': {'tāʿbudūna': 'taʿbudūna', 'yāʿbudūna': 'yaʿbudūna'}, '2:282': {'yuḍārrā': 'yuḍārra'},
    '3:151': {'الرُعۡبَ': 'الرُّعۡبَ'}, '3:178': {'ولَا': 'وَلَا'}, '3:180': {'ولَا': 'وَلَا'}, '3:181': {'وقَتۡلَهُمۡ': 'وَقَتۡلَهُمۡ', '…قَتۡلُهُمۡ': '…وَقَتۡلُهُمۡ'},
    '3:184': {' والزُّبُرِ': ' وَالزُّبُرِ', ' وبِالزُّبُرِ': ' وَبِالزُّبُرِ', ' والكِتَابِ': ' وَالكِتَابِ', ' وبِالكِتَابِ': ' وَبِالكِتَابِ'},
    '3:187': {'نُنَّّهُ': 'نُنَّهُ'}, '4:25': {'والمُحۡصَ': 'المُحۡصَ', 'والمُحۡصِ': 'المُحۡصِ'}, '4:95': {'الضَرَرِ': 'الضَّرَرِ'}, '5:57': {'والۡكُفَّارَ': 'وَالۡكُفَّارَ', 'والۡكُفَّارِ': 'وَالۡكُفَّارِ'},
    '5:112': {'طِِيعُ': 'طِيعُ'}, '6:27': {'ونَكُونَ': 'وَنَكُونَ', 'ونَكُونُ': 'وَنَكُونُ'}, '6:119': {'fuṣṣala': 'fuṣṣila'}, '6:137': {'shurakāʾihum': 'shurakāʾihim'},
    '8:50': {'وَفَّي |': 'وَفَّى |'}, '8:66': {'ضُعَفًاء': 'ضُعَفَاءَ'}, '9:19': {'ʿwa-imārata': 'wa-ʿimārata'}, '9:30': {'يُضَـٰهِـُٔونَ | yuḍāhūna': 'يُضَـٰهُونَ | yuḍāhūna'},
    '9:66': {'تٌعَذَّبۡ': 'تُعَذَّبۡ'}, '10:44': {'ولكِنَّ': 'وَلكِنَّ'}, '11:41': {'mujrāha*': 'mujrāhā*'}, '11:46': {'ṣaliḥin': 'ṣāliḥin'}, '11:111': {'وَإِِن': 'وَإِن'},
    '12:90': {'qalū': 'qālū'}, '13:5': {'أَءِنَّا | a-idhā kunnā turāban a-inna': 'أَءِنَّا | a-idhā kunnā turāban a-innā'}, '15:40': {'mukhlaṣina': 'mukhlaṣīna', 'mukhliṣina': 'mukhliṣīna'},
    '16:17': {'تَذَّّ': 'تَذَّ'}, '16:90': {'تَذَّّ': 'تَذَّ'}, '17:23': {'اُفَّّ': 'اُفَّ'}, '19:2': {'زَكَرِيَّاءُ': 'زَكَرِيَّاءَ'}, '20:135': {'الصِرَاطِ': 'الصِّرَاطِ', 'السِرَاطِ': 'السِّرَاطِ'},
    '21:67': {'اُفَّّ': 'اُفَّ'}, '21:96': {'فُتِّحَتۡ يَأۡجُوجُ وَمَأۡجُوجُ': 'فُتِّحَتۡ يَاجُوجُ وَمَاجُوجُ'}, '23:14': {'| iẓāman': '| ʿiẓāman'},
    '23:44': {'رُسُلُنَا': 'رُسُلَنَا', 'رُسۡلُنَا': 'رُسۡلَنَا'}, '26:176': {'asḥābu': 'aṣḥābu'}, '28:6': {'wa-junūdahuma': 'wa-junūdahumā', 'wa junūduhuma': 'wa-junūduhumā'},
    '29:25': {'مَوَدَّةُ بَيۡنَكُمۡ': 'مَوَدَّةُ بَيۡنِكُمۡ'}, '29:66': {'ولِيَ': 'وَلِيَ', 'ولۡيَ': 'وَلۡيَ'}, '34:19': {'baʿada': 'bāʿada'},
    '38:13': {'asḥābu': 'aṣḥābu'}, '40:51': {'رُسُلُنَا': 'رُسُلَنَا', 'رُسۡلُنَا': 'رُسۡلَنَا'}, '40:70': {'رُسُلُنَا': 'رُسُلَنَا', 'رُسۡلُنَا': 'رُسۡلَنَا'},
    '40:77': {'تُرۡجَعُونَ': 'يُرۡجَعُونَ', 'تَرۡجِعُونَ': 'يَرۡجِعُونَ'}, '42:33': {'الرِّيحِ': 'الرِّيحَ', 'الرِّيَاحِ': 'الرِّيَاحَ'}, '46:13': {'| lā khawf': '| fa-lā khawf'},
    '46:17': {'اُفَّّ': 'اُفَّ'}, '48:6': {'s-suʾ': 's-sūʾ'}, '52:21': {'| wa-ttabaʿt': '| wa-ttabaʿat', '| wattabaʿt': '| wa-ttabaʿat'},
    '73:20': {'وَنِصۡفِهُ': 'وَنِصۡفِهِ'}, '74:56': {'yadhkūrūna': 'yadhkurūna', 'tadhkūrūna': 'tadhkurūna'},
}


def variants(value, note):
    for ayah, rows in value['ayahs'].items():
        table = [(any_order(old), new) for old, new in VARIANT_SPELLED.get(ayah, {}).items()]
        for row in rows:
            marked(note, row, 'note', by=corrected('QiraatVariants'))
            for reading in row['readings']:
                marked(note, reading, 'en', 'ex', by=corrected('QiraatVariants'))
                # already in the app's letters; noted only when it changes, so these recited words stay out of
                # the search's list (build_marked_words.py reads every note)
                spelled = f"{reading['t']} | {corrected('QiraatVariants', str)(reading['tr'])}"
                for old, new in table:
                    spelled = old.sub(lambda _: new, spelled)
                for key, text in zip(('t', 'tr'), spelled.split(' | ')):
                    if text != reading[key]:
                        reading[key] = note(reading[key], text)
    for people in (value['readers'], value['transmitters']):
        for person in people.values():
            marked(note, person, 'n', by=corrected('QiraatVariants'))


def hadith_topics(value, note):
    for entry in value['entries']:
        marked(note, entry, 'title', by=corrected('HadithTopics'))


def lessons(value, note):
    """The words shown are string-catalog keys and are marked there; the Latin readings are not. The Arabic takes the
    mushaf's sukoon (teaching_sukoon.py): the course draws it in the mushaf's face, where ْ is a silent letter."""
    settled = dict(M.DATA['lessons'])
    settled.update({new: new for new in M.DATA['lessons'].values()})
    keys = M._catalog_keys()

    def reading(text):
        return settled.get(text) or M.mark_label(text)

    def walk(node, parent=''):
        if isinstance(node, dict):
            for key, inner in node.items():
                if key == 'translit' and isinstance(inner, str) and inner:
                    node[key] = note(inner, reading(inner))
                elif key == 'nameLatin' and isinstance(inner, str) and inner and inner not in keys:
                    node[key] = note(inner, M.mark_label(inner))
                elif isinstance(inner, str) and inner not in keys:
                    node[key] = note(inner, SUKOON.lesson(AR.titles_in(inner)))
                else:
                    walk(inner, key)
        elif isinstance(node, list):
            for at, inner in enumerate(node):
                if isinstance(inner, str) and inner not in keys:
                    node[at] = note(inner, SUKOON.lesson(AR.titles_in(inner)))
                else:
                    walk(inner, parent)
    walk(value)


def legend(value, note):
    """The Arabic names of a reading's colours."""
    for entry in value.get('legend', []):
        marked(note, entry, 'ar', by=AR.title)


# ------------------------------------------------------------------------------------------ the Quran itself

# The surah notes ("Except 13, revealed during the Prophet's Hijrah") in the app's spellings.
NOTE_WORDS = [('Madinan sura', 'Madinan surah'), ('Hijra', 'Hijrah'), ('Hijrahh', 'Hijrah'), ('Juhfa ', 'al-Juḥfah '), ('at Mina ', 'at Minā '),
              ('from Mina ', 'from Minā '), ('Hudaybiyya', 'Ḥudaybiyah'), ('at Arafat ', 'at ʿArafāt ')]

# Meanings whose English is the name itself keep the mark; the rest are English words.
GLOSSES = {
    'and the seen': 'and the seen', 'and seen': 'and seen', 'and (greedier) than': 'and (greedier) than', 'Ta Seem Meem': 'Ṭā Sīn Mīm',
    '(of) Ar-Raas': '(of) Ar-Rass', 'Why Why': 'Why', 'the darknessess': 'the darknesses', 'Everytime': 'Every time', 'then do tayyammum': 'then do tayammum',
    'and openly declar[ed]': 'and openly declare[d]', '[the] astraying': '[the] straying', 'the astraying': 'the straying',
    'Raina': 'Rāʿinā', 'and "Raina': 'and "Rāʿinā', 'Unzurna': 'Unẓurnā', 'Illiyin': 'ʿIlliyyīn', '(is) Illiyun': '(is) ʿIlliyyūn', 'the Kalala': 'the kalālah', 'And Ayub': 'And Ayyūb',
    'a Bahirah': 'a Baḥīrah', 'a Saibah': 'a Sāʾibah', 'Yaguth': 'Yaghūth', '(of) Zanjabil': '(of) Zanjabīl', '(of) Tubba': '(of) Tubbaʿ', 'and Dhul-kifl': 'and Dhul-Kifl',
 'and Nasr': 'and Nasr', 'and Meekael': 'and Mīkāl', '(of) Hunain': '(of) Ḥunayn',
}


def gloss(text):
    out = GLOSSES.get(text.strip())
    if out is not None:
        return text.replace(text.strip(), out)
    return M.mark(text.replace('Dhul-qarnain', 'Dhul-Qarnayn'))


def quran_pack(step, write):
    """Surah names, and the ayah line made from the pack's own Arabic (Scripts/quran_transliteration.py).
    Returns the word card's Latin for every ayah."""
    import quran_transliteration as RECITED
    pack = PACKS.Qpk(step.path.read_bytes(), 'quran')
    cursor = PACKS.Cursor(pack.eager)
    count = cursor.u32()
    out = bytearray(struct.pack('<I', count))
    first_rows = []
    for _ in range(count):
        start = cursor.p
        number = cursor.u32()
        cursor.u8()
        out += pack.eager[start:cursor.p]
        arabic, name, english, notes = [bytes(cursor.string()).decode('utf-8') for _ in range(4)]
        arabic = step.note(arabic, SURAH_ARABIC.get(number, arabic))
        name = step.note(name, SURAHS[number - 1])
        english = step.note(english, SURAH_ENGLISH.get(number) or ('Hūd' if number == 11 else 'Quraysh' if number == 106 else english))
        text = notes
        if not MARKED.search(text):
            for old, new in NOTE_WORDS:
                text = text.replace(old, new)
        notes = step.note(notes, M.mark(text))
        for field in (arabic, name, english, notes):
            out += PACKS.string_field(field.encode('utf-8'))
        start = cursor.p
        cursor.p += 36 + 1
        for _ in range(cursor.u32()):
            cursor.u32()
        for _ in range(cursor.u32()):
            cursor.string()
        first_rows.append((number, cursor.u32()))
        out += pack.eager[start:cursor.p]
    out += pack.eager[cursor.p:]
    records = pack.records()
    grammar = RECITED.Grammar()
    cards, rows = {}, []
    ends = [row for _, row in first_rows[1:]] + [len(records)]
    for (surah, first), end in zip(first_rows, ends):
        cards[surah] = []
        for row in range(first, end):
            arabic, latin, *english = records[row]
            card, line = RECITED.words(surah, row - first + 1, bytes(arabic).decode('utf-8'), grammar)
            cards[surah].append(card)
            step.note(bytes(latin).decode('utf-8'), line)
            rows.append((bytes(arabic), line.encode('utf-8'), *map(bytes, english)))
    if step.changes and write:
        by_block = collections.defaultdict(list)
        for row, block in enumerate(pack.entries):
            by_block[block].append(row)
        for index, block in enumerate(pack.blocks):
            assert by_block[index] == list(range(block['first'], block['first'] + len(by_block[index])))
            block['raw'] = b''.join(PACKS.string_field(field) for row in by_block[index] for field in rows[row])
        import build_hadith_chains as CHAINS
        pack.eager = out
        pack.fingerprint = CHAINS.fnv1a64(b''.join(b['raw'] for b in pack.blocks))
        data = pack.serialize()
        again = PACKS.Qpk(data, 'quran')
        assert [tuple(map(bytes, r)) for r in again.records()] == rows and again.surahs == pack.surahs
        step.path.write_bytes(data)
        path = step.path.parent / 'manifest.json'
        PACKS.update_manifest(step.path, data, len(pack.blocks), json.loads(path.read_text()).get('blockTargetBytes', 0))
        manifest = json.loads(path.read_text())
        manifest['transliterationNote'] = ("Ayah transliteration written from the pack's own Arabic by Scripts/quran_transliteration.py "
                                           '(through Scripts/transliteration_packs.py), with the surah names.')
        path.write_text(json.dumps(manifest, indent=2, ensure_ascii=False) + '\n')
    return cards


def word_by_word(cards):
    def change(value, note):
        for surah, ayahs in value['en'].items():
            for ayah in ayahs:
                for at, text in enumerate(ayah):
                    if text:
                        ayah[at] = note(text, gloss(text))
        for surah, ayahs in value['tr'].items():
            new = cards[int(surah)]
            assert [len(a) for a in ayahs] == [len(a) for a in new], surah
            for at, ayah in enumerate(ayahs):
                if ayah != new[at]:
                    note(' '.join(ayah), ' '.join(new[at]))
                    ayahs[at] = new[at]
    return change


def word_of_day(cards):
    def change(value, note):
        for word in value['words']:
            word['tr'] = note(word['tr'], cards[word['s']][word['a'] - 1][word['p']])
            marked(note, word, 'en')
    return change


# ------------------------------------------------------------------------------------------ hadith

def hadith_books(write):
    """The chapters' titles, the vowels of the hadiths' Arabic (Scripts/hadith_vowels.py) and the signs of their English
    (Scripts/hadith_english_signs.py), and one spelling, with its marks, of every name in it
    (Scripts/hadith_english_names.py, which writes the marks of Scripts/hadith_english_marks.py). That changes letters
    and moves words, so the search text is written again and `MOVED_WORDS` says where the words went."""
    steps, moved = [], {}
    for path in sorted((DATA / 'Hadith').glob('*.hpk')):
        step = Step(path.relative_to(DATA))
        pack = PACKS.Hpk(path.read_bytes())
        yield_book(step, pack)
        was_texts = [bytes(row[0]) for row in pack.text_rows()]
        texts = hadith_arabic(step, pack, path.stem)
        english, folds = hadith_english(step, pack, path.stem)
        moved.update({(path.stem, row[1]): (old.decode('utf-8'), new.decode('utf-8'))
                      for row, old, new in zip(pack.rows, was_texts, texts) if old != new})
        if step.changes and write:
            pack.eager = rebuilt_eager(pack)
            data = pack.serialize()
            was, again = PACKS.Hpk(path.read_bytes()), PACKS.Hpk(data)
            assert again.titles == pack.titles and again.chapters == pack.chapters
            assert [bytes(row[0]) for row in again.search_rows()] == [bytes(row[0]) for row in was.search_rows()]
            assert [bytes(row[1]) for row in again.search_rows()] == folds
            assert [bytes(row[0]) for row in again.text_rows()] == texts
            assert [[bytes(field) for field in row[1:3]] for row in again.text_rows()] == english
            assert [bytes(row[3]) for row in again.text_rows()] == [bytes(row[3]) for row in was.text_rows()]
            path.write_bytes(data)
            PACKS.update_manifest(path, data, len(pack.blocks), json.loads((path.parent / 'manifest.json').read_text()).get('blockTargetBytes', 0))
        steps.append(step)
    if moved and write:
        similar_runs(moved)
    return steps


def similar_runs(moved):
    """SimilarHadiths.qpk names the words two narrations share by their place in the text, counted in characters, so
    a vowel moves every run after it. Each run is put back on the same words; no match, score or order changes.
    `moved`: (slug, idInBook) -> the hadith's Arabic before and after. (Everything else that points into a hadith
    counts whole words, which vowels do not change.)"""
    import build_similar_hadiths as SIMILAR
    data = SIMILAR.OUT.read_bytes()
    counts = struct.unpack(f'<{len(SIMILAR.SLUGS)}I', eager_counts(data))
    lists, places = {}, {}

    def place(slug, id_in_book):
        key = (slug, id_in_book)
        if key not in places and key in moved:
            # measured the way the app holds the text: آ in its two parts
            old, new = (SIMILAR.token_offsets(text.replace('\u0622', '\u0627\u0653')) for text in moved[key])
            assert len(old) == len(new), key
            places[key] = ({start: at for at, (start, _) in enumerate(old)}, {end: at for at, (_, end) in enumerate(old)}, new)
        return places.get(key)

    def shifted(slug, id_in_book, runs):
        found = place(slug, id_in_book)
        if not found:
            return runs
        starts, ends, new = found
        return [(new[starts[at]][0], new[ends[at + length]][1] - new[starts[at]][0]) for at, length in runs]

    for index, slug in enumerate(SIMILAR.SLUGS):
        _, offset, length, raw_length = struct.unpack_from('<IIII', data, 48 + 16 * index)
        raw = SIMILAR.packs.apple_decode(data[offset:offset + length], raw_length, SIMILAR.packs.COMPRESSION_LZMA)
        count = counts[index]
        ids = struct.unpack_from(f'<{count}I', raw, 0)
        bounds = struct.unpack_from(f'<{count + 1}I', raw, 4 * count)
        base, entries = 8 * count + 4, []
        for n, id_in_book in enumerate(ids):
            at, end, records = base + bounds[n], base + bounds[n + 1], []
            while at < end:
                (book, other, tier, score, flags, runs), at = SIMILAR.unpack_record(raw, at)
                records.append((book, other, tier, score, flags, shifted(SIMILAR.SLUGS[book], other, runs)))
            entries.append((id_in_book, records))
        lists[slug] = entries
    SIMILAR.write_pack(lists)
    SIMILAR.write_samples(None, lists, {row: row for row in SIMILAR.SAMPLE_ROWS})


def eager_counts(data):
    """How many rows each book of SimilarHadiths.qpk holds, as u32s in the books' order."""
    import build_similar_hadiths as SIMILAR
    _, _, _, _, books, _, _, _, offset, length, raw_length, _, _ = struct.unpack_from(SIMILAR.packs.QPK_HEADER, data, 0)
    eager, at, counts = SIMILAR.packs.apple_decode(data[offset:offset + length], raw_length, SIMILAR.packs.COMPRESSION_LZFSE), 4, b''
    for _ in range(books):
        at += 4 + struct.unpack_from('<I', eager, at)[0]
        counts += eager[at:at + 4]
        at += 4
    return counts


def hadith_arabic(step, pack, slug):
    """Puts the vowels into the pack's blocks; returns every row's Arabic. The search text holds no vowels, so it stays."""
    words, fields, texts = VOWELS.written(slug), [[] for _ in pack.blocks], []
    for row, (arabic, *others) in zip(pack.rows, pack.text_rows()):
        text = bytes(arabic).decode('utf-8')
        texts.append(step.note(text, VOWELS.vowelled(slug, row[1], text, words)).encode('utf-8'))
        fields[row[5]] += [texts[-1], *map(bytes, others)]
    for block, own in zip(pack.blocks, fields):
        block['text'] = b''.join(PACKS.string_field(field) for field in own)
    return texts


# (slug, idInBook) -> for the narrator line and for the text, the new number of every old word, or None: nothing moved.
MOVED_WORDS = {}


def hadith_english(step, pack, slug):
    """Writes the backticks of every row's narrator line and text as the signs they stand for, and the names in them as
    the app spells them (Scripts/hadith_english_names.py); returns the two of every row, and its new search text."""
    fields, texts, unknown, signed = [[] for _ in pack.blocks], [], [], []
    for arabic, *english, _ in pack.text_rows():
        signed.append([bytes(arabic).decode('utf-8')])
        for raw in english:
            text = bytes(raw).decode('utf-8')
            signed[-1].append(SIGNS.fixed(slug, text, unknown))
            if signed[-1][-1] != text:
                SIGNS.check(text, signed[-1][-1])
    if unknown:
        sys.exit(f'{slug}: words hadith_english_signs.py does not know: {sorted(set(unknown))}')
    named, _ = ENGLISH.book([tuple(row) for row in signed])
    folds, searches = [], [([], []) for _ in pack.blocks]
    for row, (arabic, *english, grades), old, (narrator, text, *places) in zip(pack.rows, pack.text_rows(), pack.search_rows(), named):
        written = [step.note(bytes(raw).decode('utf-8'), new).encode('utf-8') for raw, new in zip(english, (narrator, text))]
        texts.append(written)
        fields[row[5]] += [bytes(arabic), *written, bytes(grades)]
        if any(places):
            assert (slug, row[1]) not in MOVED_WORDS
            MOVED_WORDS[slug, row[1]] = places
        folds.append(ENGLISH.search_text(narrator, text).encode('utf-8'))
        searches[row[5]][0].append(bytes(old[0]))
        searches[row[5]][1].append(folds[-1])
    for block, own, (arabic, english) in zip(pack.blocks, fields, searches):
        block['text'] = b''.join(PACKS.string_field(field) for field in own)
        block['search'] = search_payload(arabic, english)
    return texts, folds


def search_payload(arabic, english):
    """A search block's bytes, as `reblock_packs.merge_search` lays them out."""
    first = b''.join(fold + b'\0' for fold in arabic)
    lengths = [struct.pack('<I', len(fold)) for fold in arabic + english]
    return struct.pack('<II', len(arabic), len(first)) + b''.join(lengths) + first + b''.join(fold + b'\0' for fold in english)


# The words of a grading formula. A verdict written as a sentence is a scholar's own text and stays as he wrote it.
GRADE_WORDS = {
    'صحيح': 'صَحِيح', 'حسن': 'حَسَن', 'ضعيف': 'ضَعِيف', 'منكر': 'مُنكَر', 'موضوع': 'مَوضُوع', 'شاذ': 'شَاذّ', 'مرسل': 'مُرسَل',
    'موقوف': 'مَوقُوف', 'مقطوع': 'مَقطُوع', 'باطل': 'بَاطِل', 'متواتر': 'مُتَوَاتِر', 'إسناده': 'إِسنَادُهُ', 'سنده': 'سَنَدُهُ',
    'الإسناد': 'الإِسنَاد', 'لغيره': 'لِغَيرِه', 'جدا': 'جِدًّا', 'متفق': 'مُتَّفَقٌ', 'عليه': 'عَلَيه', 'حديث': 'حَدِيثٌ',
    'البخاري': 'البُخَارِيّ', 'مسلم': 'مُسلِم', 'ومسلم': 'وَمُسلِم',
}
GRADE_PHRASES = [('صَحِيح البُخَارِيّ', 'صَحِيحُ البُخَارِيّ'), ('صَحِيح مُسلِم', 'صَحِيحُ مُسلِم'), ('البُخَارِيّ وَمُسلِم', 'البُخَارِيُّ وَمُسلِم'),
                 ('صَحِيح الإِسنَاد', 'صَحِيحُ الإِسنَاد'), ('حَسَن الإِسنَاد', 'حَسَنُ الإِسنَاد'), ('ضَعِيف الإِسنَاد', 'ضَعِيفُ الإِسنَاد')]
GRADERS = {
    'الألباني': 'الأَلبَانِيّ', 'دار السلام': 'دَارُ السَّلَام', 'محمد فؤاد عبد الباقي': 'مُحَمَّد فُؤَاد عَبدُ البَاقِي',
    'شعيب الأرناؤوط': 'شُعَيب الأَرنَاؤُوط', 'زبير علي زئي': 'زُبَير عَلِيّ زَئِي', 'أحمد بن حنبل': 'أَحمَدُ بنُ حَنبَل',
    'محمد محيي الدين عبد الحميد': 'مُحَمَّد مُحيِي الدِّين عَبدُ الحَمِيد', 'أحمد محمد شاكر': 'أَحمَد مُحَمَّد شَاكِر',
    'بشار عواد معروف': 'بَشَّار عَوَّاد مَعرُوف', 'أبو غدة': 'أَبُو غُدَّة', 'سليم الهلالي': 'سَلِيم الهِلَالِيّ',
    'الترمذي': 'التِّرمِذِيّ', 'ابن خزيمة': 'ابنُ خُزَيمَة',
}


def grade(text):
    words = AR.WORD.findall(text)
    if not words or any(word not in GRADE_WORDS for word in words):
        return text
    text = AR.WORD.sub(lambda match: GRADE_WORDS[match.group(0)], text)
    for old, new in GRADE_PHRASES:
        text = text.replace(old, new)
    return text


def arabic_grades(step, write):
    """HadithArabicGrades.bin: the scholars and the verdicts with their marks; what follows them only moves."""
    data = step.path.read_bytes()
    assert data[:4] == b'HAG1'
    at, head = 6, bytearray(data[:6])
    for _ in range(struct.unpack_from('<H', data, 4)[0]):
        name = data[at + 1:at + 1 + data[at]].decode('utf-8')
        at += 1 + data[at]
        new = step.note(name, GRADERS.get(name, name)).encode('utf-8')
        head += bytes([len(new)]) + new
    count = struct.unpack_from('<H', data, at)[0]
    head += data[at:at + 2]
    at += 2
    for _ in range(count):
        size = struct.unpack_from('<H', data, at)[0]
        text = data[at + 2:at + 2 + size].decode('utf-8')
        at += 2 + size
        new = step.note(text, grade(text)).encode('utf-8')
        head += struct.pack('<H', len(new)) + new
    moved, rest = len(head) - at, bytearray(data[at:])
    lines = struct.unpack_from('<I', rest, 0)[0]
    place = 4 + 4 * (lines + 1) + struct.unpack_from('<I', rest, 4 + 4 * lines)[0]
    books = rest[place]
    place += 1
    for _ in range(books):
        place += 1 + rest[place]
        rows, start = struct.unpack_from('<II', rest, place)
        struct.pack_into('<I', rest, place + 4, start + moved)
        assert start + 2 * rows <= len(data)
        place += 8
    if step.changes and write:
        step.path.write_bytes(bytes(head + rest))
    return step


def chapter_headings(step, write):
    """HadithChapterHeadings.bin: the Arabic title of every heading with its marks, and the marks of the Arabic names and
    words in its English, spelled as in the hadiths (Scripts/hadith_english_names.py). The opening and closing Arabic are the published books'."""
    data = SHIPPED.read_shipped(step.path)
    assert data[:4] == b'HCH1'
    at, books = 5, []
    for _ in range(data[4]):
        name = data[at:at + 1 + data[at]]
        at += len(name)
        books.append((name, struct.unpack_from('<5I', data, at)))
        at += 20
    table, body = bytearray(data[:5]), bytearray()
    for name, (rows, count, anchors, footers, start) in books:
        offsets_at = start + 2 * rows + 8 * (anchors + footers)
        offsets = struct.unpack_from(f'<{count + 1}I', data, offsets_at)
        texts_at = offsets_at + 4 * (count + 1)
        texts, places = bytearray(), []
        for index in range(count):
            spot, end = texts_at + offsets[index], texts_at + offsets[index + 1]
            fields = []
            while spot < end:
                size = struct.unpack_from('<H', data, spot)[0]
                fields.append(data[spot + 2:spot + 2 + size].decode('utf-8'))
                spot += 2 + size
            assert len(fields) == 6
            places.append(len(texts))
            for text, new in zip(fields, ENGLISH.heading([AR.heading(fields[0]), *fields[1:]])):
                new = step.note(text, new).encode('utf-8')
                texts += struct.pack('<H', len(new)) + new
        places.append(len(texts))
        table += name + struct.pack('<5I', rows, count, anchors, footers, at + len(body))
        body += data[start:offsets_at] + struct.pack(f'<{count + 1}I', *places) + texts
    assert len(table) == at
    if step.changes and write:
        SHIPPED.write_shipped(step.path, bytes(table + body))
        assert SHIPPED.read_shipped(step.path) == bytes(table + body)
    return step


def rebuilt_eager(pack):
    """The eager section again from the (new) titles and chapters, the rows after them as they are."""
    out = b''.join(PACKS.string_field(bytes(t)) for t in pack.titles) + struct.pack('<I', len(pack.chapters))
    for cid, first_row, row_count, strings in pack.chapters:
        out += struct.pack('<iII', cid, first_row, row_count) + b''.join(PACKS.string_field(bytes(t)) for t in strings)
    return bytearray(out + bytes(pack.eager[pack.hadith_records_offset - 4:]))


def text_of(raw):
    return bytes(raw).decode('utf-8') if isinstance(raw, (bytes, bytearray)) else raw


# "as-salam" the sale is not "as-salām" the greeting; one chapter keeps a Persian word for the Ḍuḥā prayer.
BOOK_LINES = [('Delivered Later (As-Salām)', 'Delivered Later (As-Salam)'), ('Salaatut Duha (Chaast Prayers)', 'Ṣalāt aḍ-Ḍuḥā (Chāsht Prayers)')]

# Chapters whose English the source has misspelled, by book and chapter number: the name as it should stand.
CHAPTERS = {
    'abudawud': {25: 'The Office of the Judge (Kitāb Al-Aqḍiyah)'},
    'bukhari': {36: 'Shufʿah', 38: 'Transference of a Debt from One Person to Another (Al-Ḥawālah)', 50: 'Mukātab'},
    'hisn_almuslim': {23: 'Prayers upon the Prophet (ﷺ) after the tashahhud', 48: "Placing children under Allah's protection",
                      73: "When breaking fast in someone's home", 89: "To one who pronounces his love for you, for Allah's sake",
                      116: 'The Takbīr passing the black stone', 120: 'Remembrance at Muzdalifah', 131: 'How the Prophet (ﷺ) made tasbīḥ'},
    'malik': {32: 'Qirāḍ', 39: 'The Mukātab', 44: 'The Oath of Qasāmah', 45: 'Madinah'},
    'muslim': {22: 'The Book of Musāqāh'},
    'nasai': {3: 'The Book of Menstruation and Istiḥāḍah', 12: "The Book of At-Taṭbīq (Clasping One's Hands Together)", 33: 'The Book of ar-Ruqbā',
              34: 'The Book of al-ʿUmrā', 45: 'The Book of Oaths (Qasāmah), Retaliation and Blood Money'},
    'riyad_assalihin': {18: 'The Book of Miscellaneous Aḥādīth of Significant Values'},
    'shahwaliullah40': {0: 'Forty Hadith of Shāh Waliyyullāh Dehlawī'},
    'shamail_muhammadiyah': {27: 'The Words That Rasūlullāh Said Before and After Eating', 33: 'The Speech Of Rasūlullāh'},
    'thulathiyyat': {1: 'Musnad of Abū ʿAbd ar-Raḥmān ʿAbdullāh ibn ʿUmar (may Allah be pleased with them both)',
                     2: 'Musnad of Jābir ibn ʿAbdillāh al-Anṣārī (may Allah be pleased with him)',
                     3: 'Musnad of Abū Ḥamzah Anas ibn Mālik al-Anṣārī, the Servant of the Messenger of Allah (ﷺ)',
                     16: 'Musnad as-Sāʾib ibn Yazīd, of Kūfah and Madinah (may Allah be pleased with him)',
                     18: 'Musnad ʿĀmir al-Muzanī, of Makkah and Madinah (may Allah be pleased with him)',
                     28: 'Musnad Abī ʿAsīb, freedman of the Messenger of Allah (ﷺ) (may Allah be pleased with him)'},
    'tirmidhi': {10: 'The Book on Janāʾiz (Funerals)'},
    'virtues_quran': {18: 'The āyāt the Prophet (ﷺ) recited as reminders for a great need',
                      26: 'The Messenger of Allah (ﷺ) would not sleep until he recited this sūrah',
                      28: 'The Messenger of Allah (ﷺ) did not sleep until he recited this sūrah',
                      38: 'The Messenger of Allah (ﷺ) would not sleep until he recited this sūrah',
                      49: 'It is equivalent to one-fourth of the Quran', 53: 'This sūrah is equivalent to one-third of the Quran'},
}
# an-Nasa'i's chapter on the lifelong gift (العمرى) was named for the pilgrimage (العمرة): a search for that must not find it.
MISNAMED = {('nasai', 34)}


def arabic_title(raw):
    """A book's or chapter's Arabic title with its marks, and none of the sukoons a few of them carry."""
    text = text_of(raw)
    out = AR.DATA['hadith'].get(text, text).replace(AR.SUKUN, '')
    return out


def searched(title):
    """A chapter's name as `HadithFold.english` folds it."""
    plain = unicodedata.normalize('NFD', re.sub('[\u02bb\u02bc\u02be\u02bf]', '', title))
    return ''.join(c for c in plain if unicodedata.category(c)[0] not in 'PSM').lower()


def yield_book(step, pack):
    def new(raw, arabic=''):
        old = out = text_of(raw)
        for a, b in BOOK_LINES[1:]:
            out = out.replace(a, b)
        out = M.mark(out)
        if arabic:                                             # a chapter; a book's title and its author stand as they are
            out = ENGLISH.spelled(arabic, out).now
        out = step.note(old, out.replace(*BOOK_LINES[0]))
        return out.encode('utf-8') if isinstance(raw, (bytes, bytearray)) else out
    def arabic(raw):
        out = step.note(text_of(raw), arabic_title(raw))
        return out.encode('utf-8') if isinstance(raw, (bytes, bytearray)) else out
    for at in (0, 1):
        pack.titles[at] = arabic(pack.titles[at])
    for at in (2, 3):
        pack.titles[at] = new(pack.titles[at])
    slug = step.path.stem
    for chapter in pack.chapters:
        chapter[3][0] = arabic(chapter[3][0])
        named = CHAPTERS.get(slug, {}).get(chapter[0])
        chapter[3][1] = step.note(text_of(chapter[3][1]), named).encode('utf-8') if named else new(chapter[3][1], text_of(chapter[3][0]))
        # what the searches read: the name as it is written now, and as the source spelled it ("salat")
        now, before = searched(text_of(chapter[3][1])), text_of(chapter[3][3])
        if not before.startswith(now) or (slug, chapter[0]) in MISNAMED and before != now:
            both = step.note(before, now if (slug, chapter[0]) in MISNAMED else f'{now} {before}')
            chapter[3][3] = both.encode('utf-8') if isinstance(chapter[3][3], (bytes, bytearray)) else both


# ------------------------------------------------------------------------------------------ narrators

MARKED = re.compile('[āīūĀĪŪḥṣḍṭẓḤṢḌṬẒʿʾ]')


def loose(name):
    """Letters only, so the old English of a name (Hurairah, Sa'id) meets the marked one."""
    text = NAMES.plain(name).lower()
    text = re.sub(r"[^a-z ]", '', text.replace('-', ' '))
    return re.sub(r'(?<=a)i(?=[^aiu])', 'y', re.sub(r'(?<=a)u(?=[^aiu])', 'w', text)).replace('yy', 'y')


def bare(token):
    """An Arabic word written with no vowel at all."""
    parts = ARABIC.units(token)
    return len(parts) > 1 and not any(ARABIC.vowel_of(marks) for _, marks in parts) and any(ch in ARABIC.CONSONANTS for ch, _ in parts)


def arabic_words(name):
    """The words of the name as marked(name) writes them: ʿAbdullāh is one."""
    out = []
    for token in name.split():
        if out and ARABIC.skeleton(token) == 'الله' and ARABIC.skeleton(out[-1]) in ('عبد', 'عبيد'):
            out[-1] += ' ' + token
        else:
            out.append(token)
    return out


def voweled_name(name, spoken):
    """marked(name), with a word the source left without vowels (زيد) read as nearly every narrator's is."""
    tokens, out = arabic_words(name), NAMES.marked(name).split()
    if len(tokens) != len(out):
        return ' '.join(out)
    for at, token in enumerate(tokens):
        if not bare(token) or ARABIC.skeleton(token) in NAMES.WORDS or ARABIC.skeleton(token) in NAMES.OVERRIDES:
            continue
        heard = spoken.get(ARABIC.skeleton(token))
        if heard:
            word, times = heard.most_common(1)[0]
            if times >= 3 and times >= 0.9 * sum(heard.values()):
                out[at] = word
    return ' '.join(out)


def paused(word):
    """A vowelled word as it stands when nothing follows: its case ending dropped."""
    letters = AR.parse(word)
    letters[-1][1] -= AR.VOWEL | AR.STILL
    return ''.join(letter + ''.join(sorted(marks, key=lambda mark: (mark != AR.SHADDA, mark))) for letter, marks in letters)


def voweled_arabic(rows, note):
    """The Arabic of the names whose source wrote them bare: by hand, or as the narrators who share word and reading."""
    def lacking(text):
        return any(AR.incomplete(word) for word in text.split())
    shared = collections.defaultdict(collections.Counter)
    pairs = {row['id']: (arabic_words(row['name']), row['english'].split()) for row in rows}
    for words, latin in pairs.values():
        if len(words) == len(latin):
            for word, sound in zip(words, latin):
                if not lacking(word):
                    head, _, last = word.rpartition(' ')
                    shared[AR.skeleton(word), sound.lower()][(head + ' ' if head else '') + paused(last)] += 1
    for row in rows:
        by_hand = AR.DATA['narrators'].get(str(row['id']))
        if by_hand and row['name'] in by_hand[:2]:
            new = by_hand[1]
            if by_hand[2]:
                row['english'] = note(row['english'], by_hand[2])
        else:
            words, latin = pairs[row['id']]
            new = row['name']
            if len(words) == len(latin):
                new = ' '.join(shared[AR.skeleton(word), sound.lower()].most_common(1)[0][0]
                               if lacking(word) and shared.get((AR.skeleton(word), sound.lower())) else word
                               for word, sound in zip(words, latin))
        if new != row['name']:
            import build_hadith_chains as CHAINS
            old = CHAINS.packed_string(row['name'])
            assert row['head'].startswith(old)
            row['head'] = CHAINS.packed_string(new) + row['head'][len(old):]
            row['name'] = note(row['name'], new)


# Narrators whose English disagrees with their own Arabic (Ḥusayn for حُصَيْن), or took in a word of the sentence
# around the name ("he is", "called"), by the Arabic name. Found by comparing all 14,495 letter by letter, 2026-12-23.
NARRATORS = {
    'عُرْوَة بْن عَامر': 'ʿUrwah ibn ʿĀmir',
    'رَافع بْن عَمْرِو': 'Rāfiʿ ibn ʿAmr',
    'رَافع بْن عَمْرو الْغِفَارِيّ': 'Rāfiʿ ibn ʿAmr al-Ghifārī',
    'ضُبَيْعَةَ بْنِ حُصَيْنٍ الثَّعْلَبِيِّ': 'Ḍubayʿah ibn Ḥuṣayn ath-Thaʿlabī',
    'أَبِي الْحُصَيْنِ الْهَيْثَمِ بْنِ شُفَيٍّ': 'Abū al-Ḥuṣayn al-Haytham ibn Shufayy',
    'عُمَر بْن حُصَيْن': 'ʿUmar ibn Ḥuṣayn',
    'عِمْرَان بْن حُصَيْن الْخُزَاعِيِّ': 'ʿImrān ibn Ḥuṣayn al-Khuzāʿī',
    'عَبْدِ اللَّهِ وَهُوَ ابْنُ عَبْدِ الرَّحْمَنِ الأَنْصَارِيُّ الأَشْهَلِيُّ': 'ʿAbdullāh ibn ʿAbd ar-Raḥmān al-Anṣārī al-Ashhalī',
    'عَلِيٌّ ـ هُوَ ابْنُ أَبِي هَاشِمٍ': 'ʿAlī ibn Abī Hāshim',
    'وَاصِلٍ هُوَ ابْنُ السَّائِبِ': 'Wāṣil ibn as-Sāʾib',
    'أَحْمَدُ بْنُ مُحَمَّدِ بْنِ عُبَيْدِ اللَّهِ - هُوَ ابْنُ أَبِي رَجَاءٍ': 'Aḥmad ibn Muḥammad ibn ʿUbaydullāh ibn Abī Rajāʾ',
    'عَبْدُ اللَّهِ - وَهُوَ ابْنُ سَلِيطٍ': 'ʿAbdullāh ibn Salīṭ',
    'ابْنُ لَهِيعَةَ وَحَسَنُ بْنُ مُوسَى': 'Ibn Lahīʿah and Ḥasan ibn Mūsā',
    'أَبُو كَامِلٍ وَهَاشِمٌ': 'Abū Kāmil and Hāshim',
    'الْقَاسِمِ بْنِ أَبِي بَزَّةَقَالَ': 'al-Qāsim ibn Abī Bazzah',
    'لِأُهْبَانَ بْنِ صَيْفِيٍّ': 'Uhbān ibn Ṣayfī',
    'مَيمُونِ بنِ أَبِي شَبِيبٍ رَحِمَهُ اللَّه': 'Maymūn ibn Abī Shabīb',
    'لَنَا يُقَالُ لَهَا لَيْلَى': 'Laylā',
    'لَهُ يُقَالُ لَهَا كَبْشَةُ الأَنْصَارِيَّةُ': 'Kabshah al-Anṣāriyyah',
}


def narrators(step, write):
    import build_hadith_chains as CHAINS
    eager, blocks, fields = CHAINS.read_container(step.path)
    count = fields[7]
    rows = [parsed_narrator(row_id, payload) for row_id, payload in CHAINS.rows_of(blocks[0], count)]
    words, spoken = collections.defaultdict(collections.Counter), collections.defaultdict(collections.Counter)
    for row in rows:
        tokens, out = arabic_words(row['name']), NAMES.marked(row['name']).split()
        if len(tokens) == len(out):
            for token, word in zip(tokens, out):
                if not bare(token):
                    spoken[ARABIC.skeleton(token)][word] += 1
    names, open_rows = {}, []
    for row in rows:
        old = row['english']
        if not old or MARKED.search(old):
            names[row['id']] = old          # the pack gives it no English ("his father"), or it is written already
        else:
            made = next((m for m in map(NAMES.marked, [row['name']] + [f for f, _ in row['forms']]) if loose(m) == loose(old)), None)
            if made is None or any(vowelless(w) or w in BY_HAND for w in NAMES.plain(made).split()):
                open_rows.append(row)
                continue
            if made == NAMES.marked(row['name']):
                made = voweled_name(row['name'], spoken)
            names[row['id']] = made
        for one in names[row['id']].split():
            words[loose(one)][one] += 1
    for row in open_rows:
        names[row['id']] = joined_name(row['english'], words, NAMES.marked(row['name']), voweled_name(row['name'], spoken))
    for row in rows:
        row['english'] = step.note(row['english'], NARRATORS.get(row['name'], names[row['id']]))
    voweled_arabic(rows, step.note)
    if step.changes and write:
        blocks[0] = CHAINS.row_block([(row['id'], row['head'] + CHAINS.packed_string(row['english']) + row['tail']) for row in rows])
        CHAINS.write_container(step.path, eager, blocks, fields[6], fields[7])
        eager2, blocks2, fields2 = CHAINS.read_container(step.path)
        assert eager2 == eager and blocks2 == blocks and fields2[6:8] == fields[6:8]
    return words


# Words the source wrote without vowels, or that no vowelled narrator shares, read by hand.
BY_HAND = {
    'al-Harashi': 'al-Ḥarashī', 'al-Madhhiji': 'al-Madhḥijī', 'al-Usfuri': 'al-ʿUṣfurī', 'az-Zimmani': 'az-Zimmānī', 'Himas': 'Ḥimās',
    'Dirham': 'Dirham', 'al-Maliki': 'al-Mālikī', 'Ujair': 'ʿUjayr', 'Antarah': 'ʿAntarah', 'adh-Dhuhli': 'adh-Dhuhlī', 'Dumairah': 'Ḍumayrah',
    'al-Anazai': 'al-ʿAnazī', 'Yzid': 'Yazīd', 'Bs': 'ʿAbs', 'Bsah': 'ʿAbasah', 'Sudy': 'Ṣudayy', 'Sdy': 'Ṣudayy', 'Knaz': 'Kannāz',
    'Slam': 'Salām', 'Rqyah': 'Ruqayyah', 'Ynar': 'Niyār', 'Ashym': 'Ashyam', 'Bjdd': 'Bujdud', 'Khadl': 'Khālid', 'Mran': 'ʿImrān',
    'al-Shaby': 'aṣ-Ṣaḥābī', 'al-Jwyryah': 'al-Juwayriyah', 'Hdyr': 'Ḥuḍayr', 'Hdhyfah': 'Ḥudhayfah', 'al-Nmyry': 'an-Numayrī',
    'Mhmmd': 'Muḥammad', 'Qys': 'Qays', 'Makhrmah': 'Makhramah', 'Rhmh': 'Raḥimahu', 'al-Smah': 'aṣ-Ṣimmah', 'Salh': 'Ṣāliḥ', 'Jundb': 'Jundub',
    'al-Ahwd': 'al-Aḥwaḍ', 'al-Ahwl': 'al-Aḥwal', 'Bhyd': 'Buḥayd', 'Bsr': 'Busr', 'Lyy': 'ʿAlī', 'Kam': 'ʿUkām', 'al-Hady': 'al-Hādī',
    'al-Aymary': 'al-Anmārī', 'al-Aimary': 'al-Anmārī', 'Ysr': 'Yusr', 'Mws': 'Mūsā', 'Bkrah': 'Bakrah', 'Kbshah': 'Kabshah', 'Asamah': 'Usāmah',
    'Amamah': 'Umāmah', 'Llh': 'Allāh', 'Lbabah': 'Lubābah', 'Mr': 'ʿUmar', 'Zyd': 'Zayd', 'Ysar': 'Yasār', 'Khald': 'Khālid', 'Malk': 'Mālik',
    'Talb': 'Ṭālib', 'al-Harth': 'al-Ḥārith', 'Slmah': 'Salamah', 'Thabt': 'Thābit',
    'al-Hkm': 'al-Ḥakam', "L'm": 'Lām', 'Jrthwm': 'Jurthūm', 'Nashr': 'Nāshir', 'Jbl': 'Jabal', 'Skhr': 'Ṣakhr', "Mhm'": 'Mujammiʿ', "S'dy": 'Saʿīd',
    'Mghfl': 'Mughaffal', "M'd": 'Maʿd', "M'dykrb": 'Maʿdīkarib', "al-Tab'y": 'at-Tābiʿī', "M'yt": 'Muʿayṭ', 'al-Asydy': 'al-Usayyidī',
    'al-Asyda': 'al-Usayyidī', "Khnsa'": 'Khansāʾ', 'Khdham': 'Khidhām', 'Khdyh': 'Khadīj', 'Tym': 'Taym', 'Mrah': 'Murrah', "L'y": 'Luʾayy',
    "L'a": 'Luʾayy', 'al-Hmdhany': 'al-Hamdānī', 'al-Nkhfy': 'an-Nakhaʿī', "al-Fjy'": 'al-Fujayʿ', "Raf'": 'Rāfiʿ', "M'adh": 'Muʿādh',
    'al-Huraqah': 'al-Ḥuraqah', 'Ahyb': 'Uhayb', 'Mnaf': 'Manāf', 'Klab': 'Kilāb', 'Rzah': 'Rizāḥ', 'al-Za': 'al-ʿUzzā', "N'amah": 'Naʿāmah',
    'Hydah': 'Ḥaydah', 'Qbah': 'ʿUqbah', 'Arfjah': 'ʿArfajah', 'Bdallh': 'ʿAbdullāh', "R'ybah": 'Ruwaybah', "Abys'yd": 'Abū Saʿīd', 'Thryah': 'Thurayyah',
    'al-Atwl': 'al-Aṭwal',
}
VOWELLESS = re.compile(r"(?i)^(?:a\w{1,2}-)?(?:[^aeiouāīū]*|.*[^aeiouāīūy]y)$|[bcdfghjklmnpqrstvwxzḥṣḍṭẓ]{4}")


# أسيد is two names.
WHOLE = {"Asyd ibn Abi Asyd al-Tab'y": 'Asīd ibn Abī Asīd at-Tābiʿī', 'Abu Yahya Asyd ibn Hdyr': 'Abū Yaḥyā Usayd ibn Ḥuḍayr',
         'Hdhyfah ibn Asyd al-Ghifari': 'Ḥudhayfah ibn Asīd al-Ghifārī', "Abu Rfa'ah Tmym ibn Asyd": 'Abū Rifāʿah Tamīm ibn Usayd'}


def vowelless(word):
    return bool(VOWELLESS.search(re.sub('sh|kh|th|dh|gh', 'b', word)))


def joined_name(source, words, plain, whole):
    """The old English word by word: by hand, as the vowelled narrators have it, as the Arabic reads."""
    if source in WHOLE:
        return WHOLE[source]
    parts, read, heard = source.split(), plain.split(), whole.split()
    out = []
    for at, one in enumerate(parts):
        known = words.get(loose(one))
        arabic = heard[at] if len(heard) == len(parts) else ''
        if one in BY_HAND:
            out.append(BY_HAND[one])
        elif arabic and arabic != read[at]:
            out.append(arabic)
        elif known and not vowelless(known.most_common(1)[0][0]):
            out.append(known.most_common(1)[0][0])
        elif arabic and not vowelless(arabic):
            out.append(arabic)
        else:
            out.append(M.mark(one))
    text = ' '.join(out)
    return text[:1].upper() + text[1:] if text and source[:1].isupper() else text


def parsed_narrator(row_id, payload):
    cursor = PACKS.Cursor(payload)
    name = cursor.string().decode('utf-8')
    cursor.p += 16 + 24
    books = cursor.u8()
    cursor.p += 4 * books + 1          # the counts, and the generation
    head = payload[:cursor.p]
    english = cursor.string().decode('utf-8')
    tail = payload[cursor.p:]
    key = cursor.string().decode('utf-8')
    forms = []
    for _ in range(cursor.u16()):
        form = cursor.string().decode('utf-8')
        forms.append((form, cursor.u32()))
    assert cursor.remaining == 0
    return {'id': row_id, 'name': name, 'english': english, 'key': key, 'forms': forms, 'head': head, 'tail': tail}


# Names the narrator index has under another form, or not at all.
PHRASE_WORDS = {
    "Sha'tha'": 'Shaʿthāʾ', "Na'amah": 'Naʿāmah', 'Tuwalah': 'Ṭuwālah', "Sa'idi": 'Sāʿidī', "Suwa'ah": 'Suwāʾah', "Dhu'aib": 'Dhuʾayb',
    'Sadus': 'Sadūs', 'Dil': 'Dīl', 'Huraish': 'Ḥuraysh', 'Judham': 'Judhām', 'Juhainah': 'Juhaynah', "Rib'i": 'Ribʿī', 'Hirash': 'Ḥirāsh',
    'Khadij': 'Khadīj', 'Makith': 'Makīth', 'Ujrah': 'ʿUjrah', 'Khazim': 'Khāzim', 'Hims': 'Ḥimṣ', 'Nufail': 'Nufayl', "A'idh Allah": 'ʿĀʾidh Allāh',
    'Shufai': 'Shufayy', 'Dukain': 'Dukayn', 'Wahshiyyah': 'Waḥshiyyah', 'Taimiyyin': 'Taymiyyīn', 'Simnani': 'Simnānī', 'Arim': 'ʿĀrim',
    'Ubai': 'Ubayy', 'Ibna Muhammad': 'ibnā Muḥammad', 'Hajjah': 'Ḥajjāj', "Ala'": 'ʿAlāʾ', "Zakariyya'": 'Zakariyyā',
}


def phrase(english, words, key):
    """Those first, then the word list, then the narrators' own spellings for a name it does not know."""
    if MARKED.search(english):
        return english
    text = english
    for old, new in PHRASE_WORDS.items():
        text = re.sub(rf"(?<![\w'ʿʾ]){re.escape(old)}(?![\w'ʿʾ])", new, text)
    if 'عامر' in key:
        text = re.sub(r'(?<!Umm )\bAmir\b', 'ʿĀmir', text)
    text = M.mark(text)

    def known(match):
        found = words.get(loose(match.group(0)))
        return found.most_common(1)[0][0] if found and match.group(0) not in ('Ibn', 'Bint') else match.group(0)
    return re.sub(r"(?<![\wʿʾ])(?:a[a-zṣḍṭẓ]{1,2}-)?[A-Z][a-z']+(?![\wʿʾ])", known, text)


def chain_phrases(step, words, write):
    """The chains' own English for what they describe ("his father") or write by another name."""
    import build_hadith_chains as CHAINS
    eager, blocks, fields = CHAINS.read_container(step.path)
    at = fields[6]                       # the block after the books
    lines = blocks[at].decode('utf-8').split('\n')
    out = []
    for line in lines:
        key, english = line.split('\t')
        out.append(key + '\t' + step.note(english, phrase(english, words, key)))
    if step.changes and write:
        blocks[at] = '\n'.join(out).encode('utf-8')
        CHAINS.write_container(step.path, eager, blocks, fields[6], fields[7])
        assert CHAINS.read_container(step.path)[:2] == (eager, blocks)


# ------------------------------------------------------------------------------------------ all of them

JSON_PACKS = [('Islam/HisnDuas.json.xz', hisn), ('Islam/DailyReminders.json.xz', daily), ('Islam/Miracles.json.xz', miracles),
              ('Islam/NamesDetails.json.xz', names_details), ('Quran/AyahThemes.json.xz', ayah_themes),
              ('Quran/SurahSections.json.xz', surah_sections), ('Quran/QuranTopics.json.xz', quran_topics),
              ('Quran/ThematicTopics.json.xz', thematic_topics), ('Quran/QuranVocabulary.json.xz', vocabulary),
              ('Quran/QiraatVariants.json.xz', variants), ('Hadith/HadithTopics.json.xz', hadith_topics),
              ('Quran/TajweedLessons.json.xz', lessons)]


def as_shipped(path, value):
    """What a fresh build of this pack says once it is marked, for the checkers that rebuild from source."""
    next(change for name, change in JSON_PACKS if name == path)(value, plainly)
    return value


def all_steps(write):
    steps = [Step(path).json(change, write) for path, change in JSON_PACKS]
    legends = [Step(path.relative_to(DATA)).json(legend, write) for path in sorted((DATA / 'Quran').glob('Tajweed*.json.deflate'))]
    if write and any(step.changes for step in legends):
        # The app reads these from tajweed.solidpack, never from the loose files.
        build_solidpacks.build('tajweed.solidpack', build_solidpacks.FAMILIES['tajweed.solidpack'])
    steps += legends
    text = Step('Quran/quran.qpk')
    cards = quran_pack(text, write)
    steps += [text, Step('Quran/WordByWord.json.xz').json(word_by_word(cards), write),
              Step('Quran/WordOfDay.json.xz').json(word_of_day(cards), write)]
    names = Step('namesofallah.qpk')
    records = names_pack(names, write)
    names_fallback(records, names.note, write)
    steps.append(names)
    steps += hadith_books(write) + [arabic_grades(Step('Hadith/HadithArabicGrades.bin'), write),
                                   chapter_headings(Step('Hadith/HadithChapterHeadings.bin'), write)]
    people = Step('Hadith/HadithNarrators.qpk')
    words = narrators(people, write)
    chains = Step('Hadith/HadithChains.qpk')
    chain_phrases(chains, words, write)
    return steps + [people, chains]


if __name__ == '__main__':
    raise SystemExit('run Scripts/transliteration_marks.py --packs')
