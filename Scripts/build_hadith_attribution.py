#!/usr/bin/env python3
"""Whose words every hadith on the shelf ends with: marfoo' (raised to the Prophet), mawqoof (stopped
at a Companion) or maqToo' (cut off at a Successor or someone later), the first division the books of
the science make (Ibn Hajar, Nukhbat al-Fikar). Writes Resources/Data/Hadith/HadithAttribution.bin and
UnitTests/HadithAttributionSamples.swift.

Abu, 2026-11-29: "Can we also divide Hadiths by the three? Marfu mawquf and then the third one and if
u touch it it explains what it means".

It names the speaker, never the strength, and it ERRS TOWARD SAYING NOTHING: a row is placed only when
the chain and the words agree, and every rule below that cannot decide leaves the row unplaced.

  marfoo'  the row's chain reaches the Prophet (the chains pack's own verdict, `prophet`), or the
           narrator says he raised it ("عن أبي سعيد ورفعه", "يبلغ به", "رواية"), or its words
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
  A person (one of sunnah.com's, by Hadith-JSON-Engine's narrators.json) is counted by his own page. A
  name as written is counted by the name, over every chain that writes it whoever it was read as
  (2026-12-13). The engine now reads many written names as the person they are, by the men beside
  them, and those are mostly the names inside a chain, so what stays on the page of a name as written
  is no fair sample of it: "الحسن" left alone stood at the top in 18% of its raised chains, where
  "الحسن" as the books write it stands there in under 5%, and 78 sayings of al-Hasan al-Basri in
  ad-Darimi lost their maqToo'. A person is never asked by his written name: Ka'b al-Ahbar is no
  Companion for the Companions written "كعب".

  A name as written at the head of a chain that stops short (2026-12-13, Abu: "Check those and other
  ones", of the 104 rows the pooled count had moved): the count above is taken over the raised chains,
  and the head of an unraised chain is another crowd. "كعب" is Ka'b ibn Malik or Ka'b ibn Ujrah in a
  raised chain and Ka'b al-Ahbar, who never met the Prophet, at the head of every unraised one, and
  six of his sayings stood as mawqoof. So such a name is asked first by who it was at the head of the
  other unraised chains, where the engine read it as a person (HEAD_SEEN of them, HEAD_SHARE one
  generation), and by the pooled count only where too few were read. A one-word name in the accusative
  ("زيدا", "عليا") is counted with the name ("زيد"). Where the name still does not tell and the words
  open with the Companions' honorific ("أن سعدا رضي الله عنه كان يصلي"), the text has said who he is.
  All 123 mawqoof rows and all 226 maqToo' rows that rest on a name as written were read that day:
  what no rule can read is in `BY_HAND`, each with its reason.

  Left unplaced on purpose:
  - a row that only points at another ("فذكر الحديث", "وساق الحديث", "مثله", "نحوه", "بهذا
    الإسناد", "بهذه القصة"; "a similar report", "has also been transmitted"): its words are elsewhere.
  - a Successor's row that opens by telling of someone else ("عن ابن ذكوان: أن زيدا كان يشرك"),
    unless that one is known to be a Successor too: the practice is his, and he may be a Companion.
    So is "أن عكرمة بن أبي جهل كان", a name the row carries on to a father the chains never wrote.
  - a Successor's row that speaks of a father and names a Companion's son ("قال لسالم بن عبد الله:
    ما أشد ما رأيت أباك أخر المغرب", "رأيت أبي يفعل ذلك"): what it reports is the father's practice.
  - a row whose head carries a prophet's honorific ("قال سليمان بن داود عليه السلام لابنه"): the
    words of an earlier prophet are no one's of this ummah. Not where the head is a Companion the
    chains know: some prints write "علي عليه السلام".
  - a name as written that reads as a Companion's at the head of a road of fewer than three men (any
    book but the Muwatta'): no compiler stood that near a Companion, so it is a later namesake ("عن
    جرير قال: قال إبراهيم").
  - a Companion telling the Sunnah, an order or a ban, or what was done in the Prophet's time ("من
    السنة", "أمرنا", "نهينا", "كنا نفعل", "على عهد"): most scholars rule these marfoo' though they name
    no one, and the app does not rule.
  - an unraised row of the Musnad (Ahmad arranged it by Companion, of raised narrations): such a row
    is a pointer or a story of the Prophet told with "he" alone, which no rule here can read.
  - a row with no chain the app can read and no word of the Prophet.

Rows are numbered as the shelf's packs (`islam_packs.Hadith`, the app's `HadithBookData.Hadith.row`).
Rerun after any .hpk rebuild or chains rebuild (HadithAttributionTests holds the file to the samples).

    python3 Scripts/build_hadith_attribution.py [--audit KIND N]

Hadith qudsi (2026-11-30): bit 2 of the row's four bits, by the rule written over `QUDSI_BOOKS`.
Agreed upon (2026-11-30): bit 3, by the rule written over `AGREED_SAME_COMPANION`.

Layout (little endian): "HAT2", u8 books; per book u8 slug length, the slug, u32 rows, u32 where its
bits start; then each book's bits, four a row: row r at byte r / 2, bits (r % 2) * 4; the low two 0
unplaced, 1 marfoo', 2 mawqoof, 3 maqToo'; bit 2 a hadith qudsi; bit 3 agreed upon. ("HAT1" was two
bits a row.)

    python3 Scripts/build_hadith_attribution.py --audit-agreed 20   # a sample of the agreed rows, nothing written
"""
import json
import random
import re
import struct
import sys
from collections import Counter, defaultdict
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
ENGINE = ROOT.parent / "Hadith-JSON-Engine"
sys.path.insert(0, str(ROOT / "Scripts"))
from islam_packs import Hadith  # noqa: E402
import build_isnad_trees as trees  # noqa: E402
import chain_phrases  # noqa: E402

chains = trees.chains
OUT = ROOT / "Resources/Data/Hadith/HadithAttribution.bin"
SAMPLES = ROOT / "UnitTests/HadithAttributionSamples.swift"
NONE, MARFOO, MAWQOOF, MAQTOO = 0, 1, 2, 3
# Bit 2 of a row's four: a hadith qudsi (`is_qudsi`). Bit 3: agreed upon (`agreed_upon`).
QUDSI = 4
AGREED = 8
NAMES = {MARFOO: 'marfoo', MAWQOOF: 'mawqoof', MAQTOO: 'maqtoo'}

COMPANION_SHARE, COMPANION_SEEN = 0.6, 3
SUCCESSOR_SHARE, SUCCESSOR_SEEN = 0.05, 5
# A name as written at the head of an unraised chain: read as a person at the head of this many
# other unraised chains, this share of them one generation (the header's "another crowd").
HEAD_SEEN, HEAD_SHARE = 3, 0.75
# A name in a Successor's words that may be a Companion's: at the top of this share of the raised
# chains that write it (and three of them). Lower than COMPANION_SHARE on purpose: here a doubt
# leaves the row unplaced.
NAMED_SHARE, NAMED_SEEN = 0.2, 3
# People the chains cannot place because they narrate almost nothing raised, by the engine's name
# for them: Ka'b al-Ahbar embraced Islam after the Prophet's death, a Successor by every count.
LATER_BY_NAME = {'كعب الأحبار'}
# The Musnad: raised narrations by design (see the header).
NO_ATHAR = {'ahmed'}
# Rows checked by hand (the header's examples), written into the samples and asserted here.
CHECKED = {('bukhari', 1): MARFOO, ('malik', 19): MAWQOOF, ('malik', 1534): MAWQOOF,
           ('aladab_almufrad', 580): MAWQOOF, ('abudawud', 1561): MAQTOO, ('darimi', 256): MAQTOO,
           ('malik', 1470): MAQTOO, ('ahmed', 11749): NONE, ('bukhari', 4557): MAWQOOF,
           # 2026-12-13, read with the 104 rows the pooled count moved (ad-Darimi by its row id):
           ('darimi', 2583): MAQTOO,    # 3232, "عن كعب قال: عليكم بالقرآن", Ka'b al-Ahbar
           ('darimi', 2188): NONE,      # 2837, "عن الحسن: أن زيدا كان يشرك الجد", a bare Zayd
           ('darimi', 2143): NONE,      # 2792, "عن ابن ذكوان: أن زيدا كان يشرك"
           ('darimi', 1573): MARFOO,    # 2222, "عن أبي سعيد ورفعه"
           ('darimi', 2936): MAWQOOF,   # 179, "عن علي رضي الله عنه بن أبي طالب"
           ('darimi', 8): MAWQOOF,      # 657, "أن سعدا رضي الله عنه كان يصلي الصلوات كلها بوضوء"
           ('darimi', 2234): MAWQOOF,   # 2883, "سئل أبو بكر عن الكلالة"
           ('darimi', 2160): NONE,      # 2809, "عن سعيد: أن عمر كان كتب ميراث الجد"
           ('darimi', 3063): NONE,      # 306, "قال سليمان بن داود عليه السلام لابنه"
           ('muslim', 4435): NONE,      # 1751b, "أن أبا قتادة قال، وساق الحديث"
           ('abudawud', 4178): NONE,    # 4177, "أن عمارا قال تخلقت، بهذه القصة"
           ('darimi', 3308): NONE,      # 551, "عن جرير قال: قال إبراهيم", two men from ad-Darimi
           ('darimi', 3387): NONE,      # 630, Tawus: "ربما رأى ابن عباس الرأي ثم تركه"
           ('darimi', 3172): NONE,      # 415, Abu Salamah: "لو رفقت بابن عباس"
           ('darimi', 2276): NONE,      # 2925, "قاضيت إلى علي", under a chain through Ali ibn Mushir
           ('darimi', 2606): NONE,      # 3255, "أن عكرمة بن أبي جهل كان يضع المصحف على وجهه"
           ('darimi', 2500): MAQTOO,    # 3149, al-Hasan: "يكفن على قدر ما كان يلبس", "على" is no Ali
           ('darimi', 2894): MAQTOO,    # 137, Ibn al-Munkadir: "بين الله وبين عباده", no Ubadah
           ('malik', 338): NONE,        # Salim asked of his father's Maghrib on a journey
           ('malik', 54): NONE,         # Abdullah ibn Amir ibn Rabi'ah: "رأيت أبي يفعل ذلك"
           ('tirmidhi', 630): MAQTOO,   # "فقال عمر: عدل مرضي", Umar ibn Abd al-Aziz, named above
           ('abudawud', 3672): MAWQOOF,  # 3671, "عن علي عليه السلام"
           ('muslim', 7396): MAQTOO,    # Introduction 29, Tawus: "إن فلانا حدثني بكذا"
           ('nasai', 1743): NONE}       # 1738, "عن ابن أبزى، مرسل. وقد رواه ..."
# Read by hand, where no rule here can tell (2026-12-13). The top narrator is a name as written that
# two men answer to, or the chain's reader stopped a man short.
BY_HAND = {
    # ad-Darimi 263: "عن سعد أنه أتى ابن منبه فسأله عن الحسن ... ثم قال: إنا لنتحدث أو نجد في الكتب".
    # This Sa'd visits Wahb ibn Munabbih and asks after al-Hasan al-Basri: no Companion, and the
    # saying is Wahb's, a Successor's.
    ('darimi', 3020): MAQTOO,
    # ad-Darimi 2886: "عن سعد أنه كان يقرأ هذه الآية: وله أخ أو أخت لأم", Sa'd ibn Abi Waqqas's
    # reading, which the books of tafsir give under his name.
    ('darimi', 2237): MAWQOOF,
    # ad-Darimi 3386: "عن مصعب بن سعد عن سعد", his father, Sa'd ibn Abi Waqqas.
    ('darimi', 2737): MAWQOOF,
    # al-Adab al-Mufrad 138: "قال داود: كن لليتيم كالأب الرحيم", the prophet Dawud's counsel, told
    # by Abd ar-Rahman ibn Abza; "داود" in a chain is Dawud ibn Abi Hind.
    ('aladab_almufrad', 138): NONE,
    # al-Adab al-Mufrad 718: "عن سلمة قال: كان إذا اشتدت الريح يقول: اللهم لاقحا لا عقيما". Salamah
    # ibn al-Akwa' tells of someone he does not name, and other books raise it to the Prophet ﷺ.
    ('aladab_almufrad', 720): NONE,
    # ad-Darimi 3326: "عن يحيى بن الحارث عن أبي رافع قال: من قرأ حم الدخان". Which Abu Rafi' this is
    # the chain does not say: the Prophet's freedman, or the Successor of Basrah.
    ('darimi', 2677): NONE,
    # Abu Dawud 3587: a chain and a word of praise for one of its men ("ولا إخالني رأيت شاميا أفضل
    # منه، يعني حريز بن عثمان"), with no report of its own.
    ('abudawud', 3588): NONE,
}
# bukhari 4557 (4763) was NONE while its chain ended at Sa'id ibn Jubayr, a Successor whose row names a
# Companion. Since 2026-12-01 the chain is Hadith-JSON-Engine's, read with sunnah.com's tags, and reaches
# Ibn Abbas, whose words close it ("نزلت في آخر ما نزل ولم ينسخها شيء"): a Companion's word, mawqoof.

# Qudsi rows checked by hand: "I am as My servant thinks of Me" (bukhari 7405), "O My servants, I have
# forbidden injustice" (muslim 2577a), a hadith of the qudsi book; not: the hadith of intentions, a man
# saying "Allah is more just than that" (ahmed 2402), "Rabbana wa lakal-hamd" in the prayer (ahmed
# 6273), and "Allah says, {Establish the prayer for My remembrance}", a verse (muslim 1455).
CHECKED_QUDSI = {('bukhari', 7123): True, ('muslim', 6410): True, ('qudsi40', 1): True, ('bukhari', 1): False,
                 ('ahmed', 2402): False, ('ahmed', 6273): False, ('muslim', 1455): False}

# Agreed-upon rows checked by hand: the hadith of intentions in al-Bukhari (1), Muslim (1907a), Riyad and
# the Forty; "Islam is built on five" in al-Bukhari (8) and Muslim (16c, whose chain names "عبد الله"
# alone). Not: Umar's hadith of Jibril in Muslim (8a) and the Forty (2), which al-Bukhari has only from
# Abu Hurayrah; "whoever lies upon me" in Muslim's Introduction (his own words, not his Sahih).
CHECKED_AGREED = {('bukhari', 1): True, ('muslim', 4791): True, ('riyad_assalihin', 1218): True, ('nawawi40', 1): True,
                  ('bukhari', 8): True, ('muslim', 21): True, ('muslim', 1): False, ('nawawi40', 2): False,
                  ('muslim', 7371): False}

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
POINTER_AR = re.compile(r'(?<!\w)(?:فذكر|فذكره|وذكر|بمثله|مثله|بنحوه|نحوه|بمعناه|معناه|باسناده)(?!\w)|بهذا الاسناد|(?<!\w)و?زاد فيه'
                        r'|(?<!\w)[وف]?(?:ساق|اقتص) (?:الحديث|نحو|مثل|بنحو|بمثل)|والاول اتم')
# The same, said where a row opens ("بهذا الحديث قال فيه ..."). Later in a row it is a second chain
# set after a report that stands on its own ("... عن الحسن نحو حديث إبراهيم"), or a remark on it.
POINTER_OPENS = re.compile(r'^(?:\S+ ){0,5}(?:(?:ب|في )(?:هذه القصة|هذا الحديث|هذا الخبر|هذا المعنى)|ب?(?:مثل|نحو|معنى) حديث)(?!\w)'
                           r'|^مرسل(?!\w)')
POINTER_EN = re.compile(r"similar (?:report|hadith|narration)|a similar|with (?:a slight variation|the same chain)|the rest of the (?:hadith|narration)|"
                        r"has been narrated (?:on the authority|through)|this hadith has been (?:narrated|reported|transmitted)", re.I)
# Abu Dawud's translator opens a row that carries on from the one before this way; the same words at
# a row's end are Abu Dawud's remark on a report that stands on its own.
POINTER_EN_OPENS = re.compile(r"has also been (?:narrated|reported|transmitted)|tradition mentioned above|through a different chain", re.I)
POINTER_EN_WINDOW = 160
HONORIFIC = re.compile(r'رضي الله عن|رضوان الله علي')
# The narrator says he raised it, in the first words after the chain: "عن أبي سعيد ورفعه أنه قال",
# "عن أبي هريرة رواية", "يبلغ به". Only there: "فرفعه" inside a story is someone lifting something.
RAISED_OPENS = re.compile(r'^(?:\S+ ){0,2}(?<!في )(?<!لم )[وف]?(?:رفعه|يرفعه|رفعاه|يرفعانه|رفع الحديث|يرفع الحديث|يرفعان الحديث|رواية|يبلغ به|ينميه|مرفوعا)(?!\w)')
# Said beside it, the narrators differ or one of them doubts: "رفعه سفيان ووقفه مسعر", "رفعه مرة ثم
# لم يرفعه", "أحسبه رفعه". The app does not rule between them.
RAISED_WINDOW = 9
RAISED_DOUBTED = re.compile(r'لم يرفع|(?<!\w)[وف]?وقفه|موقوف|امسك عنه|(?<!\w)(?:احسبه|اظنه|اراه|شك)(?!\w)|لا اعلمه الا')
# The Companions' honorific right after the top narrator's name, and a prophet's.
HONORIFIC_OPENS = re.compile(r'^(?:\S+ ){0,1}(?:رض[يى] الله (?:تعالى )?عن(?:ه|ها|هما|هم)|رضوان الله علي(?:ه|ها|هما|هم))(?!\w)')
PROPHET_OPENS = re.compile(r'^(?:\S+ ){0,1}(?:عليه(?:ما)? (?:الصلاة و)?السلام|صلوات الله عليه)(?!\w)')
# "أن فلانا كان ..." opening a Successor's row, and the words after "أن" that are no one's name.
TELLS_OF = 'ان'
NOT_A_NAME = {'رجلا', 'رجل', 'امراة', 'امراه', 'غلاما', 'جارية', 'جاريه', 'ناسا', 'اناسا', 'قوما', 'نفرا', 'اعرابيا',
              'الناس', 'الرجل', 'المراة', 'المراه', 'الله', 'هذا', 'هذه', 'ذلك', 'من', 'ما', 'لا', 'في', 'كل', 'بعض', 'احدا', 'احد',
              'فلانا', 'فلان'}
# "His father", "your father", "my father" in a Successor's row: where the row names a son of a
# Companion ("سالم بن عبد الله", "عبد الله بن عامر بن ربيعة"), the report is of the father's practice.
FATHER = {'اباك', 'ابوك', 'ابيك', 'اباه', 'ابوه', 'ابيه'}
MY_FATHER = 'ابي'
SON_OF = ('بن', 'ابن', 'بنت')
# The longest name looked for in a row's words, and the last word of a "name" that is a chain's doubt
# filed with it ("ابن عباس أو", "السدي في"): no name, and it must not hide the name inside it.
NAME_WORDS = 6
NOT_A_NAME_END = {'او', 'في'}
# The fewest men between a compiler and a Companion (al-Bukhari's shortest chains have three), in
# every book but the Muwatta': a name as written that reads as a Companion's at the head of a shorter
# road is a later man of the same name ("عن جرير قال: قال إبراهيم", Jarir ibn Abd al-Hamid).
COMPANION_ROAD = 3
SHORT_ROADS = {'malik'}
# Companions' names that are also a word of the language: alone in a sentence they are read as the
# word ("من أسماء الله", "عبادة", "ثوب أحمر", "عقبه"), with the rest of the name as the man
# ("عبادة بن الصامت").
# Where a compiler speaks for himself after a report, by the keys of his words: what follows is his
# remark ("قال أبو عبد الرحمن: وأيمن الذي ..."), and a name in it is no part of the report. Not "قال
# عبد الله" in ad-Darimi, his own name and the Kufans' name for Ibn Mas'ud.
COMPILER_SAYS = {
    'darimi': [('قال', 'ابو', 'محمد'), ('قيل', 'لابي', 'محمد'), ('سئل', 'ابو', 'محمد'), ('قيل', 'لعبد', 'الله')],
    'abudawud': [('قال', 'ابو', 'داود')],
    'tirmidhi': [('قال', 'ابو', 'عيسي')],
    'nasai': [('قال', 'ابو', 'عبد', 'الرحمن')],
    'bukhari': [('قال', 'ابو', 'عبد', 'الله')],
    'aladab_almufrad': [('قال', 'ابو', 'عبد', 'الله')],
    'ibnmajah': [('قال', 'ابو', 'عبد', 'الله')],
    'malik': [('قال', 'مالك'), ('قال', 'يحيي')],
}
# Before a name in a row's words: the one spoken to ("يا أبا سعيد", to al-Hasan), a family ("آل
# عمر"), or a narrator of a second chain set inside the row ("ح وحدثنا جرير").
NOT_BEFORE_A_NAME = {'يا', 'ال', 'وال', 'حدثنا', 'وحدثنا', 'حدثني', 'وحدثني', 'اخبرنا', 'واخبرنا', 'اخبرني',
                     'واخبرني', 'انبانا', 'ثنا', 'نا'}
ALSO_A_WORD = {'اسماء', 'عباده', 'احمر', 'عقبه', 'سفينه', 'فضل', 'عبيد', 'نعيم', 'بشير', 'رافع', 'سهل', 'شبل',
               'مطلب', 'عدي', 'سلمه', 'سلمي'}
HONORIFIC_EN = re.compile(r"\(ra\)|\(r\.a\.?\)|may Allah be pleased with (?:him|her|them)", re.I)
# "عبد الله" alone, the Kufans' name for Ibn Mas'ud: a Successor's row that names him is not his own word.
BARE_ABDULLAH = re.compile(r'(?<!\w)[وف]?عبد الله(?! بن)(?!\w)')

# Hadith qudsi (2026-11-30, Abu: "Also if a Hadith is Hadith qudsi put that as a label"): the Prophet ﷺ
# relating what Allah said, in words that are not the Quran's. The book of forty qudsi hadiths is all of
# it. Elsewhere a marfoo' row is qudsi when its words say so ("فيما يرويه عن ربه") or when "Allah said",
# "your Lord said" or "Allah says" is followed by Allah's own words in the first person ("عبدي", "يا ابن
# آدم", "أنا", "لي") before any quotation of the Quran: a verse ("قال الله تعالى {...}") is the Quran,
# not a qudsi hadith, and "الله ورسوله أعلم", "الله أكبر" and "اللهم" are someone else speaking. It
# errs toward none: a qudsi hadith told without those words is left unmarked.
QUDSI_BOOKS = {'qudsi40'}
QUDSI_SAYS = re.compile(r'(?:فيما|في ما) (?:يروي|يرويه|روى|يحكي|يحكيه) عن (?:ربه|الله)|(?:يرويه|يروي|يحكيه) عن ربه')
QUDSI_OPEN = re.compile(r'(?<!\w)(?:قال|يقول|فيقول|ويقول) (?:الله|ربكم|ربك|ربي|الرب)(?! ?ورسوله)(?!\w)'
                        r'(?: (?:عز وجل|تبارك وتعالى|تعالى|سبحانه وتعالى|سبحانه|جل وعلا))?'
                        r'|(?<!\w)ان الله (?:عز وجل |تبارك وتعالى |تعالى )?(?:قال|يقول)(?!\w)')
QUDSI_NOT_AFTER = re.compile(r'^[\s\u200f\u200e:"«“\-،,]*(?:\{|﴿|\(|ورسوله|اكبر|اعلم|اعدل|احق|اعظم|اجل|اكرم|اعز|في كتابه|لنبيه|على لسان)')
QUDSI_FIRST_PERSON = re.compile(r'(?<!\w)(?:[وف]?[بلك]?(?:عبدي|عبادي|عبيدي|يا ابن ادم|يا بن ادم|ابن ادم|انا|اني|انني|لي|بي|مني|عندي|'
                                r'رحمتي|غضبي|عزتي|جلالي|اعددت|اوليائي|وليي|وليا|ذكرني|دعاني|سالني|احببته|احببت|نفسي|'
                                r'كذبني|شتمني|يؤذيني|اجزي|اغفر|غفرت|حرمت|اعطيته|اعطيتك|استجبت|ادخلته|اتيته|تقرب|'
                                r'خلقي|ظلي|رسولي|كتابي|جنتي|ناري|عرشي|اذهبت|ابتليت|انزلت|اظلمتك|اعلمك|ارض|انظروا))(?!\w)')
QUDSI_WINDOW = 220


def fold(text):
    return TASHKEEL.sub('', text or '').replace('أ', 'ا').replace('إ', 'ا').replace('آ', 'ا')


def generations(chain_rows):
    """Who is of which generation, as the header tells it:
      a narrator id          1 (a Companion), 2 (a Successor or later), or absent: a person, by his page
      ('name', written)      the same for a name as written, over the raised chains that write it
      'heads'                {written name: 1, 2 or None}: who the name was at the head of the unraised
                             chains whose men told (HEAD_SEEN of them)
      'alias'                a one-word name in the accusative -> the name it is counted with
      'known', 'named'       every written name as words, and those that may be a Companion's
      'articled'             the names the chains write with the article ("الحسن", never "العمر")
      'people'               the ids the engine files as a person"""
    seen = defaultdict(Counter)
    heads = defaultdict(Counter)
    article = defaultdict(Counter)
    known = set()
    people, later = engine_people()
    for key, (parsed, raw, keys) in chain_rows.items():
        for path in trees.paths(parsed):
            for depth, node in enumerate(path, start=1):
                if not node.narrator:
                    continue
                written = written_name(node, keys)
                if written:
                    known.add(written)
                    first = next((k for k in keys[node.first:node.last + 1] if k), '')
                    if node.joint and first[:1] in ('و', 'ل'):
                        first = first[1:]
                    article[written.split()[0]][first.startswith('ال') and len(first) > 3 and first != 'الله'] += 1
                if parsed['prophet']:
                    seen[node.narrator][min(depth, 2)] += 1
                    if written:
                        seen[('name', written)][min(depth, 2)] += 1
                elif depth == 1 and written and node.narrator in people and key[0] not in NO_ATHAR:
                    heads[written][node.narrator] += 1
    # "زيدا" is "زيد" in the accusative, where the name is the commoner of the two ("عمرا" is "عمرو").
    alias = {}
    for written in sorted(known):
        if ' ' in written or len(written) <= 3 or not written.endswith('ا'):
            continue
        base = 'عمرو' if written == 'عمرا' else written[:-1]
        if base in known and (sum(seen.get(('name', base), Counter()).values())
                              > sum(seen.get(('name', written), Counter()).values())):
            alias[written] = base
            seen[('name', base)].update(seen.pop(('name', written), Counter()))
            if written in heads:
                heads[base].update(heads.pop(written))
    out = {}
    for narrator, counts in seen.items():
        total = sum(counts.values())
        share = counts[1] / total
        if total >= COMPANION_SEEN and share >= COMPANION_SHARE:
            out[narrator] = 1
        elif total >= SUCCESSOR_SEEN and share <= SUCCESSOR_SHARE:
            out[narrator] = 2
    for person in later:
        out[person] = 2
    head_generation = {}
    for written, readers in heads.items():
        total = sum(readers.values())
        if total < HEAD_SEEN:
            continue
        share = Counter()
        for person, count in readers.items():
            share[out.get(person)] += count
        head_generation[written] = (1 if share[1] >= HEAD_SHARE * total else
                                    2 if share[2] >= HEAD_SHARE * total else None)
    named = set()
    for narrator, counts in seen.items():
        if isinstance(narrator, tuple) and counts[1] >= NAMED_SEEN and counts[1] >= NAMED_SHARE * sum(counts.values()):
            named.add(tuple(narrator[1].split()))
    named |= {tuple(written.split()) for written, g in head_generation.items() if g == 1}
    # A relation the engine filed as a name ("له", "أبوه") names no one, nor does a word of the language.
    named = {name for name in named
             if len(name) > 1 or not (chain_phrases.relation_alone(name[0]) or name[0] in ALSO_A_WORD)}
    # A name as written is asked by the name alone (`generation_of`): its own page's count goes.
    for narrator in [n for n in out if not isinstance(n, tuple) and n not in people]:
        del out[narrator]
    out.update(people=people, heads=head_generation, alias=alias, named=named,
               known={name for name in (tuple(written.split()) for written in known) if name[-1] not in NOT_A_NAME_END},
               articled={word for word, counts in article.items() if counts[True] > counts[False]})
    return out


def engine_people():
    """The narrator ids Hadith-JSON-Engine files as a person (every other id is a name as written), and
    those of them LATER_BY_NAME names. The chains pack carries the engine's ids
    (Scripts/import_engine_chains.py) and no word of which is which."""
    body = json.loads((ENGINE / 'db/isnad/narrators.json').read_text(encoding='utf-8'))
    people = {entry['id'] for entry in body['narrators'] if entry.get('sunnah')}
    later = {entry['id'] for entry in body['narrators'] if entry.get('sunnah') and entry['name'] in LATER_BY_NAME}
    assert len(later) == len(LATER_BY_NAME), later
    return people, later


def written_name(node, keys):
    """The name a chain writes for a narrator, folded as the chains file a name."""
    return chains.narrator_key(chains.node_key(node, keys)) or ''


def name_generation(written, generation):
    """A written name's generation at the head of an unraised chain: by who it was at the head of the
    others where enough were read, else by the raised chains that write it."""
    written = generation['alias'].get(written, written)
    if written in generation['heads']:
        return generation['heads'][written]
    return generation.get(('name', written))


def generation_of(node, keys, generation):
    """A narrator's generation: a person's by his own page, a name as written's by the name written
    here (`name_generation`)."""
    if not node.narrator:
        return None
    if node.narrator in generation['people']:
        return generation.get(node.narrator)
    return name_generation(written_name(node, keys), generation)


def name_at(words, at, generation):
    """The longest written name the chains know that starts at `tokens[at]`, as (words, length), or
    None. A name of several words may sit behind a joined particle ("بابن عباس", "لأبي هريرة"). A
    one-word name must be written as the chains write it: "عليَّ" (upon me) is not Ali,
    "عُمُر" (a lifetime) and "العمر" not Umar, "معاذ الله" not Mu'adh, "آل عمران" not Imran."""
    tokens, plain, marked = words
    known, alias, articled = generation['known'], generation['alias'], generation['articled']
    raw = plain[at]
    firsts = [tokens[at]]
    for prefix in ('و', 'ف', 'ل', 'ب', 'ك'):
        if raw.startswith(prefix) and len(raw) > len(prefix) + 1:
            word = chains.norm_name(raw[len(prefix):])
            firsts.append('ابو' if word in ('ابي', 'ابا') else word)
    for length in range(min(NAME_WORDS, len(tokens) - at), 1, -1):
        rest = tuple(tokens[at + 1:at + length])
        for first in firsts:
            if (first,) + rest in known:
                return (first,) + rest, length
    vowelled = bool(TASHKEEL.search(marked[at]))
    for prefix in ('', 'و', 'ف', 'ل', 'ب'):
        if prefix and not (raw.startswith(prefix) and len(raw) > len(prefix) + 2):
            continue
        bare = raw[len(prefix):]
        has_article = bare.startswith('ال') and len(bare) > 3 and bare != 'الله'
        name = chains.norm_name(bare)
        name = alias.get(name, name)
        if (name,) not in known or has_article != (name in articled):
            continue
        if vowelled and (name == 'علي' and 'لِ' not in marked[at] or name == 'عمر' and 'مَ' not in marked[at]):
            continue
        # Unvowelled "على" (upon), which the chains' keys fold into "علي".
        if name == 'علي' and not vowelled and marked[at].rstrip('،.:؛ ').endswith('ى'):
            continue
        if name == 'معاذ' and at + 1 < len(tokens) and tokens[at + 1] == 'الله':
            continue
        return (name,), 1
    return None


def words_of(slug, raw, keys, start):
    """A row's words after `start`, up to its compiler's own remark, three ways: folded as the chains
    file a name, as keyed (the article kept), and as the row vowels them."""
    tokens, plain, marked = [], [], []
    for token, key in zip(raw[start:], keys[start:]):
        if not key:
            continue
        word = chains.norm_name(key)
        tokens.append('ابو' if word in ('ابي', 'ابا') else word)
        plain.append(key)
        marked.append(token)
    cut = min((at for said in COMPILER_SAYS.get(slug, ()) for at in range(len(plain) - len(said) + 1)
               if tuple(plain[at:at + len(said)]) == said), default=len(plain))
    return tokens[:cut], plain[:cut], marked[:cut]


def names_in(words, generation):
    """Every name the chains know in a row's words, each read at its longest, as (where, words): "عمر
    بن الخطاب" and "أبا سعيد الخدري" in a sentence meet the names their chains carry, and "عمر بن عبد
    العزيز" is not "عمر"."""
    tokens, plain, _ = words
    at = 0
    while at < len(tokens):
        found = name_at(words, at, generation)
        if found is None:
            at += 1
            continue
        yield at, found[0]
        at += found[1]


def names_a_companion(words, generation, later=frozenset()):
    """Whether the words name someone who may be a Companion (`named`). Not the one spoken to, a
    family or a narrator of a second chain (NOT_BEFORE_A_NAME); not a man the chains do not know by
    the nisba that follows ("أبي سعيد الوحاظي"); and not a bare name the row gives in full as a later
    man's (`later`: "عمر" in a row that says "عمر بن عبد العزيز")."""
    tokens, plain, _ = words
    for at, name in names_in(words, generation):
        if name not in generation['named']:
            continue
        if at and plain[at - 1] in NOT_BEFORE_A_NAME:
            continue
        after = plain[at + len(name)] if at + len(name) < len(plain) else ''
        if name[0] == 'ابو' and after.startswith('ال') and after.endswith('ي') and len(after) > 4:
            continue
        if len(name) == 1 and name[0] in later:
            continue
        return True
    return False


def later_namesakes(slug, parsed, raw, keys, generation):
    """The first names of the men a row names in full who are no Companion ("عمر" of "عمر بن عبد
    العزيز"): said again alone in the same row, the name is theirs. Not the men of the chain below its
    head: they lived after the saying, and "قاضيت إلى علي" under a chain through "علي بن مسهر" is Ali
    ibn Abi Talib."""
    below = {at for path in trees.paths(parsed) for node in path[1:] for at in range(node.first, node.last + 1)}
    where = [at for at, key in enumerate(keys) if key]
    return {name[0] for at, name in names_in(words_of(slug, raw, keys, 0), generation)
            if len(name) > 1 and name not in generation['named'] and where[at] not in below}


def tells_of_unknown(words, generation):
    """Whether a row opens by telling of someone else ("أن زيدا كان يشرك") whom the chains do not know
    for a Successor: by his name, or because the row goes on to a father the chains never wrote ("أن
    عكرمة بن أبي جهل كان يضع المصحف", the Companion, where "عكرمة" alone is Ibn Abbas's freedman)."""
    tokens, plain, _ = words
    if len(tokens) < 2 or tokens[0] != TELLS_OF or plain[1] in NOT_A_NAME:
        return False
    found = name_at(words, 1, generation)
    if found is None:
        return False
    after = 1 + found[1]
    if after < len(tokens) and tokens[after] in SON_OF:
        return True
    return name_generation(' '.join(found[0]), generation) != 2


def tells_of_his_father(words, tops, generation):
    """Whether a Successor's row speaks of a father ("ما أشد ما رأيت أباك", "رأيت أبي يفعل ذلك", "أن
    أباه كان يفعل ذلك") and names a son of someone who may be a Companion, at its head (`tops`) or in
    its words: what it reports is the father's."""
    tokens, plain, _ = words
    if not any(word in FATHER or word == MY_FATHER and name_at(words, at, generation) is None
               for at, word in enumerate(plain)):
        return False
    names = list(tops) + [name for _, name in names_in(words, generation)]
    for name in names:
        son = next((at for at, word in enumerate(name) if word in SON_OF and at), None)
        if son is not None and name[son + 1:] in generation['named']:
            return True
    return False


def classify(slug, item, chain, generation, why):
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
    opening = re.sub(r'[^\w ]', ' ', matn)
    opening = ' '.join(opening.split())
    if RAISED_OPENS.search(opening):
        if RAISED_DOUBTED.search(' '.join(opening.split()[:RAISED_WINDOW])):
            why['none: raised by one narrator\'s word, not by another\'s'] += 1
            return NONE
        why['marfoo: the narrator says he raised it'] += 1
        return MARFOO
    if (POINTER_AR.search(matn) or POINTER_EN.search(english) or POINTER_OPENS.search(opening)
            or POINTER_EN_OPENS.search(english[:POINTER_EN_WINDOW])):
        why['none: points at another narration'] += 1
        return NONE
    if RULING_AR.search(matn) or RULING_EN.search(english):
        why['none: the Sunnah, an order or the Prophet\'s time'] += 1
        return NONE
    if slug in NO_ATHAR:
        why['none: an unraised row of the Musnad'] += 1
        return NONE
    paths = trees.paths(parsed)
    people = generation['people']
    if PROPHET_OPENS.search(opening) and not any(
            path and path[0].narrator in people and generation.get(path[0].narrator) == 1 for path in paths):
        why['none: an earlier prophet\'s words'] += 1
        return NONE
    found = set()
    for path in paths:
        value = generation_of(path[0], keys, generation) if path else None
        if (value == 1 and path[0].narrator not in people and len(path) < COMPANION_ROAD
                and slug not in SHORT_ROADS):
            value = None
        # A name the chains cannot place, and the text says who he is: "أن سعدا رضي الله عنه كان".
        if (value is None and path and path[0].narrator and path[0].narrator not in people
                and HONORIFIC_OPENS.search(opening)):
            value = 1
        found.add(value)
    if found == {1}:
        why['mawqoof'] += 1
        return MAWQOOF
    if found == {2}:
        words = words_of(slug, raw, keys, last + 1)
        if (names_a_companion(words, generation, later_namesakes(slug, parsed, raw, keys, generation)) or HONORIFIC.search(matn) or HONORIFIC_EN.search(english)
                or BARE_ABDULLAH.search(matn)):
            why['none: a Successor\'s row naming a Companion'] += 1
            return NONE
        if tells_of_unknown(words, generation):
            why['none: a Successor telling of someone the chains cannot place'] += 1
            return NONE
        tops = [tuple(written_name(path[0], keys).split()) for path in paths if path]
        if tells_of_his_father(words, tops, generation):
            why['none: a Successor telling of his father, a Companion'] += 1
            return NONE
        why['maqtoo'] += 1
        return MAQTOO
    why['none: the top narrator\'s generation is unknown'] += 1
    return NONE


def is_qudsi(slug, item, attribution):
    """Whether the row is a hadith qudsi (the rule above QUDSI_BOOKS)."""
    if slug in QUDSI_BOOKS:
        return True
    if attribution != MARFOO:
        return False
    arabic = fold(item.arabic)
    if QUDSI_SAYS.search(arabic):
        return True
    for match in QUDSI_OPEN.finditer(arabic):
        after = arabic[match.end():match.end() + QUDSI_WINDOW]
        if QUDSI_NOT_AFTER.match(after):
            continue
        # Allah's own words come before any verse the hadith goes on to quote.
        spoken = re.split(r'[{﴿]', after, maxsplit=1)[0]
        if QUDSI_FIRST_PERSON.search(spoken):
            return True
    return False


# Agreed upon (2026-11-30, Abu: "Yes agreed upon is fire"): muttafaq 'alayh, a hadith al-Bukhari and Muslim
# both narrated, from the same Companion (the sense Ibn Hajar and an-Nawawi give the term). Muslim's
# Introduction is his own words, not his Sahih, and counts for neither side. A row is agreed upon when:
#   - an anthology's compiler says so of it: an-Nawawi's "متفق عليه" in Riyad as-Salihin, Ibn Hajar's in
#     Bulugh al-Maram ("Agreed upon"), "(Bukhari and Muslim.)" in Mishkat, "[Bukhari & Muslim]" in the
#     Forty, "related by Muslim (also by al-Bukhari)" in the forty qudsi. Only the compiler's word counts
#     in these books: where he names one of the two, the row is left unmarked even if the other has it.
#   - it is a row of al-Bukhari or Muslim and the other Sahih has the same hadith from the same Companion:
#     a row of the other book on its similar list whose chain names a Companion this row's chain names,
#     at a similarity of AGREED_SAME_COMPANION or more (the two often word it differently: Muslim's
#     version of "the angels pray for him while he sits in his place of prayer" carries it inside a
#     longer hadith); where either chain's Companion is not read, AGREED_UNREAD_COMPANION. Also the
#     rows of the two Sahihs an anthology's statement quotes (AGREED_QUOTED), and, twice over, a row of
#     theirs that is the same narration as one found agreed, from the same Companion (al-Bukhari 50, the
#     hadith of Jibril from Abu Hurayrah, whose similar list does not reach Muslim's, as his 4777 does),
#     or at AGREED_QUOTED where a Companion is not read (`bare` says when a name does not tell).
#   - it is any other book's row (not an anthology's) with the same narration (the narrowest point's
#     measure, `trees.SAME_NARRATION_SCORE`) as an agreed row of al-Bukhari AND one of Muslim, its
#     Companion the same where both are read.
# Measured against an-Nawawi's word, his own statements left out of the rule (`--audit-agreed`): of the
# 488 rows of the two Sahihs that Riyad's "متفق عليه" quotes, 396 are found; of the 336 that Riyad gives to
# one of the two, 23 are called agreed, and the ones read by hand were each a hadith the other Sahih does
# carry from the same Companion (Riyad names the book whose wording it quotes). Thirty agreed rows drawn
# at random and read by hand: 29 right, the one doubtful an-Nasa'i's "eat sahur" from Abu Hurayrah, which
# the two Sahihs have from Anas. Missed by design: a hadith the two word too differently to match (al-
# Bukhari 50, Jibril's hadith from Abu Hurayrah, 57 against his own 4777). A row whose text only points
# at another ("مثله", "نحوه") is never matched: its words are elsewhere.
AGREED_SAME_COMPANION = 40
AGREED_UNREAD_COMPANION = 70
AGREED_QUOTED = 90
AGREED_ANTHOLOGIES = {'riyad_assalihin', 'bulugh_almaram', 'mishkat_almasabih', 'nawawi40', 'qudsi40', 'shahwaliullah40'}
AGREED_AR = re.compile(r'متفق عليه')
AGREED_EN = re.compile(r'(?<!origin is )(?<!basis is )\bAgreed upon\b', re.I)
SOURCES_EN = re.compile(r'[\[(]([^\[\]()]*)[\])]|(?:related|reported|transmitted) by ([^.\]]*)', re.I)


def states_both(item):
    """Whether an anthology's compiler says al-Bukhari and Muslim both narrated the row."""
    if AGREED_AR.search(fold(item.arabic)):
        return True
    text = re.sub(r'\s+', ' ', item.text or '').strip()
    if AGREED_EN.search(text):
        return True
    for bracket, sentence in SOURCES_EN.findall(text[-220:]):
        sources = bracket or sentence
        if 'Bukh' in sources and re.search(r'\bMuslim\b', sources):
            return True
    return False


def agreed_upon(chain_rows, shelves, stated):
    """The rows agreed upon, by the rule over AGREED_SAME_COMPANION; `stated` is the anthology rows whose
    compilers say so."""
    similar_rows = trees.read_similar()
    scores = trees.SCORES
    sahih = set()
    for slug in ('bukhari', 'muslim'):
        sahih |= {(slug, row.idInBook) for row in shelves[slug].rows if slug == 'bukhari' or row.chapterId != 0}
    tops, pointing = {}, set()
    for key, (parsed, raw, keys) in chain_rows.items():
        book = trees.SLUGS.index(key[0])
        found = set()
        for path in trees.paths(parsed):
            if path:
                part = trees.path_keys(path, book, keys)[0]
                if part[0] == 'n':
                    found.add(part[1])
        tops[key] = found
        if len(trees.substance(raw, parsed)) < 3:
            pointing.add(key)

    def score(a, b):
        tier, value = scores.get((a[0], a[1], b[0], b[1]), (trees.similar.TIER_SIMILAR, 0))
        return 101 if tier != trees.similar.TIER_SIMILAR else value

    # A bare name does not tell two Companions apart: a name of one or two words that fuller names of
    # more than one man begin ("عبد الله" alone: Ibn Umar, Ibn Mas'ud, Ibn Amr). The identities pack keeps
    # such a name apart where it cannot tell whose it is, and Muslim 16c's "عبد الله" is al-Bukhari 8's
    # Ibn Umar: two chains that differ only by one are read as a Companion not read.
    trees.shelf_links(chain_rows)
    going_on = defaultdict(set)
    for words in set(trees.WORDS.values()):
        for cut in range(1, min(len(words), 3)):
            going_on[words[:cut]].add(words[cut:cut + 2])

    def bare(narrator):
        return len(going_on.get(trees.WORDS.get(narrator, ()), ())) > 1

    def companions(a, b):
        """True or False where both chains name their Companions, None where either is not read."""
        if not (tops.get(a) and tops.get(b)):
            return None
        if tops[a] & tops[b]:
            return True
        return None if any(bare(n) for n in tops[a] | tops[b]) else False

    def members(key, book):
        return [(slug, i) for slug, i, _ in similar_rows.get(key, []) if slug == book and (slug, i) not in pointing]

    agreed = set()
    for key in sahih - pointing:
        other = 'muslim' if key[0] == 'bukhari' else 'bukhari'
        for member in members(key, other):
            if member not in sahih:
                continue
            same = companions(key, member)
            if same is False:
                continue
            if score(key, member) >= (AGREED_SAME_COMPANION if same else AGREED_UNREAD_COMPANION):
                agreed.add(key)
                break
    for key in stated:
        agreed.add(key)
        for book in ('bukhari', 'muslim'):
            agreed |= {m for m in members(key, book) if m in sahih and score(key, m) >= AGREED_QUOTED}
    for _ in range(2):
        found = set()
        for key in agreed & sahih:
            for book in ('bukhari', 'muslim'):
                for m in members(key, book):
                    same = companions(key, m)
                    if m in sahih and same is not False and score(key, m) >= (
                            trees.SAME_NARRATION_SCORE if same else AGREED_QUOTED):
                        found.add(m)
        agreed |= found
    for slug in trees.SLUGS:
        if slug in ('bukhari', 'muslim') or slug in AGREED_ANTHOLOGIES:
            continue
        for row in shelves[slug].rows:
            key = (slug, row.idInBook)
            if key in pointing:
                continue
            sides = [any(m in agreed and score(key, m) >= trees.SAME_NARRATION_SCORE and companions(key, m) is not False
                         for m in members(key, book)) for book in ('bukhari', 'muslim')]
            if all(sides):
                agreed.add(key)
    return agreed


def measure_agreed(chain_rows, shelves, stated):
    """The rule held to an-Nawawi's word, his own statements left out of it: of the rows of the two Sahihs
    a Riyad row quotes (AGREED_QUOTED) where he says "متفق عليه", how many the rest of the rule finds, and
    of those quoted where he names one of the two ("رواه البخاري", "رواه مسلم"), how many it calls agreed."""
    similar_rows = trees.read_similar()
    riyad = shelves['riyad_assalihin']
    both, one = set(), set()
    for index, row in enumerate(riyad.rows):
        key = ('riyad_assalihin', row.idInBook)
        arabic = fold(riyad.item(index).arabic).replace('\u200f', '')
        says_both = key in stated
        says_one = re.search(r'رواه (?:البخار[يى]|مسلم)\s*\)', arabic) and not says_both
        for slug, i, tier in similar_rows.get(key, []):
            value = trees.SCORES.get((key[0], key[1], slug, i), (2, 0))
            if slug not in ('bukhari', 'muslim') or (value[0] == 2 and value[1] < AGREED_QUOTED):
                continue
            if slug == 'muslim' and shelves['muslim'].rows[[r.idInBook for r in shelves['muslim'].rows].index(i)].chapterId == 0:
                continue
            if says_both:
                both.add((slug, i))
            elif says_one and (slug == 'bukhari') == ('البخار' in arabic):
                one.add((slug, i))
    both, one = both - one, one - both
    found = agreed_upon(chain_rows, shelves, {key for key in stated if key[0] != 'riyad_assalihin'})
    print(f'   held to Riyad: {len(both & found)} of the {len(both)} Sahih rows it calls agreed upon are found; '
          f'{len(one & found)} of the {len(one)} it gives to one of the two are called agreed')


def main():
    chain_rows, _ = trees.read_chains()
    generation = generations(chain_rows)
    why = Counter()
    books = []
    placed = {}
    qudsi = set()
    shelves, stated = {}, set()
    for slug in trees.SLUGS:
        shelf = shelves[slug] = Hadith(slug)
        values = []
        for index, row in enumerate(shelf.rows):
            item = shelf.item(index)
            value = classify(slug, item, chain_rows.get((slug, row.idInBook)), generation, why)
            if (slug, row.idInBook) in BY_HAND:
                value = BY_HAND[(slug, row.idInBook)]
                why['read by hand'] += 1
            if is_qudsi(slug, item, value):
                qudsi.add((slug, row.idInBook))
                value |= QUDSI
            if slug in AGREED_ANTHOLOGIES and states_both(item):
                stated.add((slug, row.idInBook))
            values.append(value)
            placed[(slug, row.idInBook)] = (index, value & 3)
        books.append((slug, values))
    agreed = agreed_upon(chain_rows, shelves, stated)
    for slug, values in books:
        for index, row in enumerate(shelves[slug].rows):
            if (slug, row.idInBook) in agreed:
                values[index] |= AGREED
    for key, expected in CHECKED.items():
        assert placed[key][1] == expected, (key, placed[key][1], expected)
    for key, expected in CHECKED_QUDSI.items():
        assert (key in qudsi) == expected, (key, expected)
    for key, expected in CHECKED_AGREED.items():
        assert (key in agreed) == expected, (key, expected)

    header = b'HAT2' + struct.pack('<B', len(books))
    table_size = sum(1 + len(slug.encode()) + 8 for slug, _ in books)
    start = len(header) + table_size
    table, bits = b'', b''
    for slug, values in books:
        packed = bytearray((len(values) + 1) // 2)
        for row, value in enumerate(values):
            packed[row // 2] |= value << ((row % 2) * 4)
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
        assert all((read[begin + r // 2] >> ((r % 2) * 4)) & 15 == v for r, v in enumerate(values)), slug

    print(f'   qudsi {len(qudsi)}: ' + ' '.join(f'{slug}={n}' for slug, n in Counter(s for s, _ in qudsi).most_common()))
    print(f'   agreed upon {len(agreed)} ({len(stated)} by the anthologies\' own word): '
          + ' '.join(f'{slug}={n}' for slug, n in Counter(s for s, _ in agreed).most_common()))
    if '--audit-agreed' in sys.argv:
        measure_agreed(chain_rows, shelves, stated)
        count = int(sys.argv[sys.argv.index('--audit-agreed') + 1])
        for slug, id_in_book in random.Random(int(sys.argv[sys.argv.index("--audit-agreed") + 2]) if len(sys.argv) > sys.argv.index("--audit-agreed") + 2 else 13).sample(sorted(agreed - stated), min(count, len(agreed - stated))):
            item = shelves[slug].item(placed[(slug, id_in_book)][0])
            print(f'-- {slug}:{id_in_book} | {((item.narrator or "") + " " + (item.text or "")).strip()[:160]}'.replace('\n', ' '))
        return
    if '--audit-qudsi' in sys.argv:
        count = int(sys.argv[sys.argv.index('--audit-qudsi') + 1])
        shelves = {}
        for slug, id_in_book in random.Random(11).sample(sorted(qudsi), min(count, len(qudsi))):
            shelf = shelves.setdefault(slug, None) or Hadith(slug)
            shelves[slug] = shelf
            item = shelf.item(placed[(slug, id_in_book)][0])
            print(f'-- {slug}:{id_in_book} | {(item.text or "")[:170]}'.replace('\n', ' '))
        return
    values_only = [(slug, [v & 3 for v in values]) for slug, values in books]
    totals = Counter(v for _, values in values_only for v in values)
    rows = sum(totals.values())
    print(f'{OUT.relative_to(ROOT)}: {rows} rows in {len(books)} books, {len(data)} bytes, read back and verified')
    print(f'   marfoo {totals[MARFOO]}, mawqoof {totals[MAWQOOF]}, maqtoo {totals[MAQTOO]}, unplaced {totals[NONE]}; '
          f'{sum(1 for n, g in generation.items() if g == 1 and isinstance(n, int))} Companions and {sum(1 for n, g in generation.items() if g == 2 and isinstance(n, int))} '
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
              '',
              '    /// Rows checked by hand for hadith qudsi (the script\'s CHECKED_QUDSI), and how many it marks.',
              '    static let qudsi: [(slug: String, idInBook: Int, isQudsi: Bool)] = ['
              + ', '.join(f'("{slug}", {i}, {"true" if v else "false"})' for (slug, i), v in sorted(CHECKED_QUDSI.items())) + ']',
              f'    static let qudsiCount = {len(qudsi)}',
              '',
              '    /// Rows checked by hand for agreed upon (the script\'s CHECKED_AGREED), and how many it marks.',
              '    static let agreed: [(slug: String, idInBook: Int, isAgreed: Bool)] = ['
              + ', '.join(f'("{slug}", {i}, {"true" if v else "false"})' for (slug, i), v in sorted(CHECKED_AGREED.items())) + ']',
              f'    static let agreedCount = {len(agreed)}',
              '}', '']
    SAMPLES.write_text('\n'.join(lines))
    print(f'{SAMPLES.relative_to(ROOT)} written ({len(picks)} rows)')


if __name__ == '__main__':
    main()
