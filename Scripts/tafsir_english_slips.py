#!/usr/bin/env python3
"""Correct the typing and scanning slips in the English tafsirs of Ibn Kathir and Maarif ul-Quran, and in the English
introductions to the surahs (surahinfos.qpk: Maududi and Ibn Ashur).

What was wrong (Abu, 2026-12-25: "check all random capitals in the middle of the word throughout the whole app"):
- Ibn Kathir: a stray letter before a word ("nAllah's statement", "tThis was recorded"), words run together ("theOrphan",
  "withHim"), a dozen passages whose transliteration came through in a lost font's codes ("Abba0s", "Al-Hلasan"), and eight
  places where a heading and the end of an ayah were left as rubble ("NnA ?").
- Maarif ul-Quran: a 1, or a capital I, scanned for an l ("a1-Qur'an", "Allah Ta` a1a", "wi11"), and the same joined words.

- Ibn Kathir: every question mark but 20 was gone; tafsir_questions.py puts back some 2,170 (2026-12-26).
- Ibn Kathir and Maarif: about 25 pages that say a stretch twice, where two halves of the page overlap.
- Maarif: 0 for the O of "O believers", some 500 times; and some 13,000 gaps at an apostrophe ("Allah Ta` ala").
- All of them: plain misspellings ("authenic", "considred"), and words the printed page broke at the end of a line
  ("misguid- ance"; in Maarif over 600 words still carried that hyphen: "Su-rah", "re-turn"). Those are listed in
  tafsir_english_misspelt.json, with the names that came out wrong ("Mulhammad", "Ibn Kathlr").
- Maarif: its Arabic was typed on an Urdu keyboard (ی ک ہ ۃ for ي ك ه ة), which the app's Arabic face showed as white discs:
  `arabic_letters` gives 14,000 words Arabic's letters. Its lines of Urdu and Persian poetry keep their own.

Only what is listed changes, and in the Arabic only the letters it is typed with: the mushaf's spelling of a quoted ayah is
Scripts/tafsir_quran_words.py's. The scholars' words stay as they were published, so the names keep the spelling each tafsir
uses ("Al-Bukhari", "Sayyidna"). A small number after a word in Maarif is one of its notes and stays.

The packs come from another repo (Tafsir-Corpus), so run this again after a new one, then tafsir_quran_words.py and
build_tafsir_keywords.py. It is idempotent.

    python3 Scripts/tafsir_english_slips.py [--check | --show]
"""
import hashlib
import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "Scripts"))
import reblock_packs as rp  # noqa: E402
import tafsir_questions as questions  # noqa: E402

TAFSIR = ROOT / "Resources/Data/Tafsir"
MANIFEST = TAFSIR / "manifest.json"


def table(text):
    """"wrong > right" on each line. " | " stands for a new paragraph, "" for nothing."""
    pairs = (line.strip().split(" > ") for line in text.strip().splitlines())
    return {old.replace(" | ", "\n\n"): new.replace(" | ", "\n\n").replace('""', "") for old, new in pairs}


# Two words, or more, run together, wherever they stand.
JOINED = """after which, this honor, would have, the disbeliever, and honorable, that people, would happen, the disbelievers,
    the idolators, the believers, those who, who associate, following the, the seven, you while, righteousness while, their sorrow,
    clothes according, my people, unseen of, and days, torment and, so that, the punishment, the sins, the orphan, not under,
    lowest depth, fixed inheritance, what Allah, with Him, with Allah, appointed meeting, but those, immediate torment, of Surat,
    of resurrection, the Ayat, and Divinity, to You, and He, Allah mentioned, family to, benefit of, and guard, noise during, the plural,
    judgment and, have they, this event, in bondage, to Sayyidna, Ibn Kathir, Ibn Abi"""
JOINED = {"".join(words.split()): " ".join(words.split()) for words in JOINED.split(",")}
JOINT = re.compile(rf"(?<![A-Za-z'’\-])(?:{'|'.join(sorted(JOINED, key=len, reverse=True))})(?![A-Za-z'’])", re.I)
SENTENCE = re.compile(r"(?<=[a-z]{2}[.?!;])(?=[A-Z][a-z])")

KATHIR = table("""
    ProphetShu` > Prophet Shu`
    KhalilAr-Rahman > Khalil Ar-Rahman
    YawmAl-Furqan > Yawm Al-Furqan
    AsSalat > As-Salat
    WellAcquainted > Well-Acquainted
    Islamas Friends > Islam as Friends
    animals werein > animals wherein
    HSe > He
    t It is also > It is also
    A'0ishah > A'ishah
    A0ya0t > Ayat
    Aya0t > Ayat
    A0yah > Ayah
    Abba0s > Abbas
    Al- Awfi > Al-`Awfi
    Al-A mash > Al-A`mash
    An-Nasa0 i > An-Nasa'i
    An-Nasa0 0 > An-Nasa'i
    Abi Hلa0tim > Abi Hatim
    Ar-Rab0 bin > Ar-Rabi` bin
    Adل-Dلahلhلa0k > Ad-Dahhak
    Al-Hلasan > Al-Hasan
    Al-Basلri > Al-Basri
    Qata0dah > Qatadah
    Bukha0ri > Bukhari
    Sa 0d > Sa`id
    Yazل0d > Yazid
    Khaلlid > Khalid
    Sلahih > Sahih
    Sلahل0hلs > Sahihs
    Qur a0n. refers > Qur'an, refers
    Qur a0n > Qur'an
    Shayaلtin > Shayatin
    Ma0lik > Malik
    Muhلammad , > Muhammad ﷺ,
    Muhلammad > Muhammad
    Mu0sa0 > Musa
    Tana0wush؟ > Tanawush?
    Raz0n > Razin
    Abi Tلalhلah > Abi Talhah
    Muja0hid > Mujahid
    Hلawshab > Hawshab
    Jar0r > Jarir
    Atلa0 Al-Khura0sa0ni > `Ata' Al-Khurasani
    Ikrimah, Ata0 , Atلiyah > `Ikrimah, `Ata', `Atiyah
    Qitلm0r > Qitmir
    Hلudaybiyyah > Hudaybiyyah
    adultery؟) Ma0 iz > adultery?) Ma`iz
    from Allah؟ )2:140(. Al-Hasan > from Allah?) (2:140). Al-Hasan
    and An-Nasa ®299؛. Allah's > and An-Nasa'i. Allah's
    bin Sar ®299؛ Imam > bin Sari'. Imam
    Al-" ®256؛لs bin > Al-`As bin
    Zina ®257 | ؛ Allah's > Zina | Allah's
    Qiblah @ Direction of the Prayer > Qiblah (Direction of the Prayer)
    yet it = was > yet it was
    Jihad = in My > Jihad in My
    about you.\\” Qatadah > about you.' Qatadah
    the truth.\\” They > the truth.' They
    أَنصَارٖ< > أَنصَارٖ
    Al-Masj id > Al-Masjid
    ## brahim's > ## Ibrahim's
    small n large > small and large
    Condition of ppl > Condition of People
    take it as"See the full heading "This is useful advice which Allah tells us Luqman gave, so thatpeople may follow it and take it as a > take it as a
    by His com"See the full heading"Allah tells us that He is the One Who has subjugated the sea so thatships may sail on it by His command > by His command
    i.e. , by > i.e., by
    Allahand believe > Allah and believe
    idolators andto > idolators and to
    `even befor e > `even before
    we canspend > we can spend
    closecompanions > close companions
    the Dayof > the Day of
    and dwellingplace > and dwelling place
    the endof the Surah It > the end of the Surah. It
    of the Gatherin > of the Gathering
    what hascome > what has come
    then Heexplains > then He explains
    He isthe > He is the
    that noone > that no one
    onthe Day > on the Day
    disbelievers orone > disbelievers or one
    and someof > and some of
    Jibrilbecause > Jibril because
    imeaning > meaning
    ameans > means
    faces) iuntil > faces) until
    surely withold > surely withhold
    whose forhead > whose forehead
    the Hearafter > the Hereafter
    Hud'speople > Hud's people
    withexpulsion > with expulsion
    thedisbeliever's > the disbeliever's
    Actionsattractive > Actions attractive
    (so do)the > (so do) the
    of them;meaning > of them; meaning
    be grateful.means > be grateful. means
    himself.is similar > himself. is similar
    All-Wise.meaning > All-Wise. meaning
    understand not.the > understand not the
    than Him)to > than Him) to
    women)until > women) until
    Righteous &the Sinners > Righteous and the Sinners
    Tawhل0d > Tawhid
    Sa0lim > Salim
    Quraysh. Qu ? s? ? ? ? A ? Nuh complains about his Encounter with His People Allah tells > Quraysh. | ## Nuh complains about his Encounter with His People | Allah tells
    (Nuh) said, NnA ? What Nuh said when He called His People to Allah > (Nuh) said, | ## What Nuh said when He called His People to Allah
    meaning, nd He, eeA ? The Jinns Affirmation that Allah does not have a Wife and Children Allah says, > meaning, | ## The Jinns Affirmation that Allah does not have a Wife and Children | Allah says,
    vain speakers. peakersieA ھ The Qur'an is a Reminder Then Allah says, > vain speakers.) | ## The Qur'an is a Reminder | Then Allah says,
    recited. rec?kA ? The Cause of rejecting the Day of Judgement is Love of the World and Heedlessness of the Hereafter Concerning > recited.) | ## The Cause of rejecting the Day of Judgement is Love of the World and Heedlessness of the Hereafter | Concerning
    two routes. Another Hadith: Hadith;uA ? give less > two routes. | (give less
    two routes. Another Hadith: Hadit u ?? ? u A ? Threatening the Mutaffifin with standing before the Lord of all that exists Then > two routes. | ## Threatening the Mutaffifin with standing before the Lord of all that exists | Then
    Truly, ! TrulrsA ? the Record > Truly, the Record
    قَلْبُهُ، قu | uA ay! But on > قَلْبُهُ» | (Nay! But on
    Allah says, uuA ? "What > Allah says, "What
""")
# A heading that swallowed the paragraph after it. "/" is where the heading ends; with nothing before it, the line was never a heading.
RUN_ON = """/ Allah described the House as a safe resort
    / Allah describes the regret of the disbelievers
    / Allah refutes those who prohibit any type
    People of the Fire will dispute and curse Each Other / Allahmentioned what
    / Allah mentions the rebellion, defiance
    / Allah says, We saved Lut
    / Prophet Shu`ayb forbade his people
    / Allah describes the way the disbelievers answered
    / Ibn `Abbas commented on Allah's statement
    / Allah says, this is a declaration
    / Allah encourages the believers to show enmity
    / Allah encourages His Prophet against hypocrites
    / After Allah mentioned the sins of the hypocrites
    / This is the description of the believers from whom
    / Allah the Exalted here explains His order
    The Evidence of the Truthfulness of the Qur'an / Muhammad ﷺ then argued
    / Meaning; Then after Nuh We sent
    Shu` ayb's threatening of His People / When the Prophet of Allah
    / Allah, the Exalted, informs that He is the All-Knower
    / Allah states that Musa reminded his people
    / Allah states that this Qur'an is a Message
    / This refers to another category of animals
    / He selected him, as Allah says
    Another Hadith / Imam Ahmad reported from Abu Hurayrah
    Prohibition of Unlawful Killing / Allah forbids killing
    / If you are looking for position, we will
    / Let there be among those whom He resurrects
    Do not feel sorry because the Idolators do not believe / Allah consoles His
    This World is the Place of Trial / Then Allah tells us
    The Story of the People of Al-Kahf / Here Allah tells us
    The Location of the Cave / This indicates that
    The Story of repairing the Wall / Allah tells us
    The Story of Dhul-Qarnayn / Allah says to His Prophet
    The Story of Zakariyya and His Supplication for a Son / The discussion about
    Allah commanded Musa to go to Fir`awn to convey the Message / Allah said
    Musa showed Fir`awn all of the Signs but He did not believe / Concerning Allah's statement
    The Punishment of As-Samiri and the burning of the Calf / Thereupon
    How the Idolators mocked the Prophet / Allah tells His Prophet
    The Prophet Ayyub / Allah tells us about Ayyub
    Man's Development from Infancy to Old Age / His saying
    / Allah tells us how perfect is His knowledge
    / Allah tells us that Nuh, peace be upon him, invoked
    Mention of Other Nations / Allah says
    The Disbelievers' Hope when death approaches / Allah tells us about what
    / Allah tells them how much they wasted
    Shirk is the Worst form of Wrong, its Practitioner shall never succeed. / Allah threatens those
    / This is also part of His complete power
    / Allah tells us about the disbelief, rebellion
    Between Musa, peace be upon him, and the Sorcerers / Allah describes the actual
    Verily, it is a Sarh Mumarrad of Qawarir / Sarh means a palace
    The Evildoers cannot escape from Allah / Allah said
    Allah will fulfill the Hopes of the Righteous / Allah's saying
    The Command to uphold the Ties of Kinship and the Prohibition of Riba / Allah commands giving
    Creation, Provision, Life and Death are all in the Hand of Allah / Allah says
    / This is useful advice which Allah tells us Luqman
    The Might and Power of Allah / Allah tells us
    / Allah tells us that He is the One Who has subjugated
    The State of the People of Faith and Their Reward / Allah states
    Whoever annoys Allah and His Messenger , is cursed in this World and the Hereafter / Here,
    The Prophet was sent to all of Mankind / Allah says to His servant
    How the Disbelievers asked about when the Resurrection wouldhappen, and the Response to Them / Allah tells us how
    The Wisdom behind delaying the Punishment / Then Allah says
    / Allah tells us that the longer the son of Adam
    / Allah points out His great might and power
    / Allah glorified Himself and states
    / Allah tells us that His servant and Messenger Dawud
    Allah is Sufficient for His Servant / Allah says
    How to supplicate / After condemning the idolators
    One of the Attributes of the Disbelievers is That they dispute theAyat of Allah -- and The Consequences of that / Allah tells us that noone
    The Command to call upon Allah / By His grace
    The Call to Tawhid / Allah says
    The intimate Companions of the Idolators make Evil Actionsattractive to Them / Allah tells us that He
    The Qur'an and the Proofs of its Truth / Allah says
    Making Legislation for the Creatures is Shirk / Allah says
    / Allah tells us that He is the Creator, Sovereign
    Allah has no Offspring / Allah says
    / Allah states to us His judgement
    The Reward of the Disbelievers and the Believers / Allah says
    Exposing the Hidden Secret of the Hypocrites / Allah says
    The Disbelievers wonder at the Message and Resurrection / Allah said
    Affirming the News of the Resurrection / The Commander of the faithful
    Affirming Tawhid and annulling the Plots of the Idolators. / This is the position
    The Story of ` Ad / Allah states that
    The Permissibility of being Kind to Disbelievers who do not fight against the Religion / And Allah's statement
    Everything praises and glorifies Allah / Allah states that everything
    Reminding of Allah's Blessing by the springing of Water and the Threat of It being taken away / Demonstrating how merciful
    Man is Impatient / Allah informs about man
    Certainty will Occur at the Time of Death. / Allah Informs of the Condition
    Everyone will know what He has brought on the Day of Judgement / Concerning
    The Reward of the Righteous &the Sinners / Allah informs of what
    The Interpretation of the Word Buruj / Allah swears by the heaven
    / Imam Ahmad recorded from Suhayb
    A Discussion of Allah's Favor upon His Messenger / Concerning Allah's statement
    / Concerning Allah's statement,
    / This was said by Masruq"""
RUN_ON = [(title.strip(), body.strip()) for title, body in (line.strip().split("/", 1) for line in RUN_ON.splitlines())]
RUN_ON = [(re.compile(rf"(?m)^## +{re.escape(title) + ' +' if title else ''}(?={re.escape(body)})"), f"## {title}\n\n" if title else "") for title, body in RUN_ON]
# A letter that belongs to no word, before one that begins with a capital: "nAllah's statement", "GIbn Jarir".
STRAY = re.compile(r"(?<![A-Za-z'`’\-؀-ۿ])[A-Za-z](?=(?:Hence|Fasiq|The|They|This|Then|Also|Allah|Ibn|Muhammad|Imam|At-Tirmidhi|Recorded|Malik|Heraclius|"
                   r"Abu|Al-Bukhari|While|Elsewhere|Al-Kahf|Safwan|Similarly|When|Sending|Likewise|In|We|Al-`Awfi|As|Az-Zamakhshari)(?![A-Za-z]))")
# The passage on Amin repeats its last page after its end.
REPEAT = " rgiveness). veneooA ? "

MAARIF = table("""
    AbU Dawud > Abu Dawud
    Ibn AbI Waqqas > Ibn Abi Waqqas
    as rujz or rUz > as rujz or rijz
    the word: alJ1 (Allah) has been pre-ceded > the word: الله (Allah) has been preceded
    on the letter: sUi (ta' is > on the letter: اَلتَاء (ta') is
    A11ah > Allah
    X11-Merciful > All-Merciful
    H1a as His > ala as His
    Allah Ta` a1 is > Allah Ta` ala is
    1lm al-Kalam > Ilm al-Kalam
    (i1m al-Ghayb > (ilm al-Ghayb
    A1lamah > Allamah
    A1im > Alim
    U1ama > Ulama
    Sa1ah > Salah
    Sa1am > Salam
    Sa1ihin > Salihin
    Sa1w. > Salwa.
    Ta1ib > Talib
    Alhamdu1i11ah > Alhamdulillah
    Al-hamdu1i11ah > Al-hamdulillah
    Ah1-ul-Bait > Ahl-ul-Bait
    1Iajj > Hajj
    1Iudhayfah > Hudhayfah
    Mau1ana > Maulana
    Mau1na > Maulana
    1sra'il > Isra'il
    1sma'il > Isma'il
    Isma1 > Isma'il
    Isma` i1 > Isma` il
    Ismai1 > Ismail
    Isra’ i1 > Isra’ il
    1bn Anas > Ibn Anas
    (al-1man > (al-Iman
    Is1am > Islam
    Da1a'il > Dala'il
    Hi1al > Hilal
    'I1ham > 'Ilham
    I1ham > Ilham
    Rasu1 > Rasul
    I1alal > Halal
    Jabra'i1 > Jabra'il
    1t to pray > it to pray
    it 1s proved > it is proved
    شَيۡـٔٗا 1f That > شَيۡـٔٗا That
    1f (and placed > (and placed
    Holy Prophet , 1n was > Holy Prophet ﷺ was
    ﷺ . 1n al has > ﷺ has
    (1o) here > (10) here
    0 Allah, Lord > O Allah, Lord
    general 1Q community > general community
    Hud rx..ll., 1c is > Hud (علیہ السلام) is
    Ibrahim rX...JI _L was > Ibrahim (علیہ السلام) was
    (Lot) tX..JI ...lc. > (Lot) (علیہ السلام).
    Holy Prophet r1..,, LI in > Holy Prophet ﷺ in
    Holy Prophet , U1 and > Holy Prophet ﷺ and
    Khadijah 4.U1 who > Khadijah ؓ who
    Holy Prophet a1JI to > Holy Prophet ﷺ to
    Holy Prophet a1ii and > Holy Prophet ﷺ and
    Aslami ,.L .1JI used > Aslami ؓ used
    Ya` qub X11 appears > Ya` qub (علیہ السلام) appears
    Holy Prophet , ..Is .l3 where > Holy Prophet ﷺ where
    Prophet NuhI is > Prophet Nuh (علیہ السلام) is
    (Ad-burr A1 Manthur) > (Ad-Durr al-Manthur)
    [ A1.-Bahr > [ Al-Bahr
    [ A1-B4r > [ Al-Bahr
    'Alusi in R4-ul- > 'Alusi in Ruh-ul-
    from 4km al Qur'n > from Ahkam al-Qur'an
    ` Abbas 4his > ` Abbas his
    Volume V1) > Volume VI)
    Islam an6 its > Islam and its
    shuddering4for > shuddering for
    Sahih a1 Bukhari > Sahih al-Bukhari
    detail:makhan41 > detail:
    helper.makhan37 > helper.
    valid.makhan30 > valid.
    marriage.makhan38 > marriage.
    parents.mmmm18 > parents.
    99:7)mmmm48 > 99:7)
    narrationsmmmm35 > narrations
    nausea. Makhan38The > nausea. The
    elaboration: | Makhan36 | Firstly > elaboration: | Firstly
    naked. | Mmmm50 | As > naked. | As
    success. | Mmmm48 | Also > success. | Also
    ] | Mmmm55 | In keeping > ] | In keeping
    SharT'ah > Shari'ah
    revealedI. > revealed.
    alSuyuti > al-Suyuti
    CommentarySequence of > Commentary | Sequence of
    RabI' > Rabi'
    TakmIl' > Takmil'
    WasiIah > Wasilah
    IIadith > Hadith
    YaSin > Ya Sin
    Ya RasulAllah > Ya Rasulallah
    ya RasulAllah > ya Rasulallah
    ya rasulAllah > ya rasulallah
    annaka rasulAllah > annaka rasulallah
    SubhanAllah > Subhan Allah
    qalAllah > qal Allah
    uI-Ma ani > ul-Ma` ani
    TafsIr > Tafsir
    DIn > Din
    Ar-RUm > Ar-Rum
    AIi > Ali
    Abu-D-Darda > Abu-d-Darda
    SUrah > Surah
    Mu hammadTaqi > Muhammad Taqi
    Ma’ arifulQur’ an > Ma’ ariful Qur’ an
    HatimAl-Busti > Hatim Al-Busti
    MazharI > Mazhari
    TahaudPrayer > Tahajjud Prayer
    SubhanaRabbiyal-A` 1a > Subhana Rabbiyal-A` la
    person, Iacking > person, lacking
    Ietter > letter
    Iight humor > light humor
    lbn > Ibn
    lmam > Imam
    lsa > Isa
    twentyfive > twenty-five
    Sayyidna Muhammad .i" , yet > Sayyidna Muhammad ﷺ", yet
    as His Messenger . In > as His Messenger. In
    good deeds_ Now > good deeds. Now
    verse (16o) here > verse (160) here
    verse 8o, let > verse 80, let
    السلام) .1s been > السلام) been
    السلام) .1t obviously > السلام). It obviously
    of Torah, o4 (criterion) > of Torah, furqan (criterion)
    phrase X5, 1 Ali nafilatan lak > phrase nafilatan lak
    said: yl;Sll'-I I '"'Y' and > said: and
    (p1. of Shahid) > (pl. of Shahid)
    ` Abdullahibn ` Abbas > ` Abdullah ibn ` Abbas
    ` Aliand > ` Ali and
    ` Andan, > ` Adnan,
    turn backon > turn back on
    bygiving > by giving
    bythe word > by the word
    clearlydeclares > clearly declares
    in this directon > in this direction
    followsme > follows me
    friends forthose > friends for those
    confidence inhim > confidence in him
    employed inits > employed in its
    are inthe > are in the
    focus onthe > focus on the
    Salahhas > Salah has
    slavegirls > slave girls
    their socalled > their so-called
    strong youngman > strong young man
    strong youngmen > strong young men
    a wellknown > a well-known
    benefitof ankind > benefit of mankind
    the everday > the everyday
    Fullfilled stood > Fulfilled stood
    the doctrine so.as so as > the doctrine so as
    in despair.ll > in despair.
    itself.has indicated > itself has indicated
    or when.he > or when he
    setting.has > setting has
    building and.well > building and well
    Sayyi.dna > Sayyidna
    in Tafs.ir: > in Tafsir:
    (sidq:truth) > (sidq: truth)
    in Qiya.mah > in Qiyamah
    (mutaffifin)and > (mutaffifin) and
    Bismillahir-Rahma.nir-Rahim > Bismillahir-Rahmanir-Rahim
    authentic riway.ah > authentic riwayah
    (takdhib:falsification) > (takdhib: falsification)
    And he.will > And he will
    from Qatdaha:sv (Ibn > from Qatadah (Ibn
    (al-qawl:what > (al-qawl: what
    that the.Holy Prophet > that the Holy Prophet
    has said in.Hujjatullah > has said in Hujjatullah
    in _principle > in principle
    accepting and al'_ matters > accepting and all matters
    punitive_ tax > punitive tax
    forbid the_ Unfair > forbid the Unfair
    A` l-mul_Muwaqqi` in > A` lam-ul-Muwaqqi` in
    will _definitely > will definitely
    conditions,_ not > conditions, not
    comes to exist_ Since > comes to exist. Since
    of Allah, _therefore > of Allah, therefore
    that his Book_ (the > that his Book (the
    their power_ and > their power and
    asked for_" It > asked for." It
    Supporters)._ Most > Supporters). Most
    the ear_ ly commentators > the early commentators
    ask any_ more > ask any more
    Ibn-u1_-Khaitham > Ibn-ul-Khaitham
    saying "_ and Allah > saying "and Allah
    Hereafter_one in Hell > Hereafter: one in Hell
    loving style _ adopted > loving style adopted
    desire it_ not that > desire it, not that
    her husband _ | Early > her husband | Early
    Commentary_ | The > Commentary | The
    Commentary _ | And > Commentary | And
    Sequence _ _ | The > Sequence | The
    (Ruh al-Ma'an~i ( > (Ruh al-Ma'ani)
    Ibn Jar~r, > Ibn Jarir,
    علیہ السلام)~ and > علیہ السلام) and
    Holy Prophet ~..L ..1L ! t and > Holy Prophet ﷺ and
    Holy Prophet ﷺ ~ said > Holy Prophet ﷺ said
    'Shirk' ~,. and > 'Shirk' and
    The word ~ISJI (The > The word الکتاب (The
    The word: u.~ (Sadaqah) > The word: صدقہ (Sadaqah)
    Sayyidna ~Yusuf > Sayyidna Yusuf
    Creator of ~suf, > Creator of Yusuf,
    seduced ~suf? > seduced Yusuf?
    Sayyidna ~suf~ received > Sayyidna Yusuf received
    Dalhhak jw SII ,~ ~j puts > Dahhak (رح) puts
    the word:..~a (shahid) > the word: شَاهِد (shahid)
    الْمُسْتَقْدِمِينَ ~.A11 have > الْمُسْتَقْدِمِينَ have
    Abu Hurairah~aow ) > Abu Hurairah ؓ)
    Qur’ an: ~t.17 ~I a ; (In it > Qur’ an: (In it
    as hadd (.~-), is > as hadd, is
    word o=ff "Baldah" > word "Baldah"
    Musa ~JI realized > Musa (علیہ السلام) realized
    blessed wives iii ~ of > blessed wives of
    replied aU~ jy 'Never > replied 'Never
    الا بخیر ~ > الا بخیر
    hadith are:.;- I, If+ ly,, (You > hadith are: (You
    al-idtirariyy„ > al-idtirariyy"
    and Ólan in > and élan in
    has bees% stated > has been stated
    towards Allah. =Hence > towards Allah. Hence
    as hasan=See Mishkah > as hasan. See Mishkah
    2\\. =87.48 > 2\\. = 87.48
    § I am > • I am
    a °°supernatural" event > a "supernatural" event
    lahu (°tc to whom > lahu ('to whom
    of sue} desirable > of such desirable
    { keep to) one > [ keep to ] one
    { from fighting)...) > [ from fighting ]...)
    { initial) settlement > [ initial ] settlement
    { Your) wrath > [ Your ] wrath
    { with you ] > [ with you ]
    trees { Trn.}] > trees (Trn.)]
    Al-Mal} shar > Al-Mahshar
    (Mul} ammad Taqi > (Muhammad Taqi
    حٰمۗ Ǻ > حٰمۗ
    الْعَلِيْمِ Ą > الْعَلِيْمِ
    الْمَصِيْرُ Ǽ > الْمَصِيْرُ
""")
# "a1-Qur'an", "Ruh-u1-Ma’ ani", "Allah Ta` a1a", "Bani Isra'i1", "wi11 be", "A11 of them".
ELL = [(re.compile(p), new) for p, new in (
    (r"(?<![A-Za-z0-9])([AaUu])1(?=-)", r"\1l"), (r"(?<![A-Za-z0-9])a1a(?![A-Za-z0-9])", "ala"), (r"(?<=['’])i1(?=i?(?![A-Za-z0-9]))", "il"),
    (r"(?<![A-Za-z])A[Ii]-(?=[`'‘’]?[A-Z])", "Al-"),                                             # "AI-Qurtubi"
    (r"(?<![A-Za-z0-9])([Ww])i11(?![A-Za-z0-9])", r"\1ill"), (r"(?<![A-Za-z0-9])A11(?![A-Za-z0-9])", "All"),
    # The salutation read as a dollar, a quotation mark as a degree sign, a bracket as a brace, and the line before a reference.
    (r"(Holy Prophet(?: Muhammad)?) \$", r"\1 ﷺ"), (r"°", "'"), (r"happenings > is", "happenings is"), (r"\{ ((?!\d+\})[^{}()\[\]]{1,30})\}", r"[ \1 ]"),
    (r" ?_+ ?(?=\d+:\d+(?:-\d+)?\))", " ("), (r" ?_+ ?(?=\[ ?\d)", " "), (r"(\((?:رح|عل[^()]{1,20})\)) *([،؛])", r"\1\2"))]
# An Arabic question mark, comma or semicolon in an English sentence.
STOPS = {"؟": "?", "،": ",", "؛": ";"}
COLON = re.compile(r"(?<=[A-Za-z])؛(?=\s*\n|\s\([؀-ۿ])")
STOP = re.compile(r"(?:(?<=[A-Za-z])|(?<=[A-Za-z][)'\"])|(?<=(?:رح|ام)\)))[؟،؛](?![؀-ۿ])")
# The salutation was one glyph, and it fell out: "the Prophet , and", "(O Muhammad )". The space before the stop is where it stood.
SALUTE = re.compile(r"\b(Prophet|Messenger|Messenger of Allah|Muhammad)(?: +[,.] *ﷺ| +(?=[,.;:?!)](?!\.| may Allah's peace)))")
COMMA = re.compile(r"(?<=[a-z]{2}),(?=[A-Za-z]{2})")


# The introductions to the surahs, from two books typed by hand: "lbn Hisham", "## xName", "when Revelation Was resumed", "a]so".
INTRO_PACK = "surahinfos"
INTRO = table(r"""
    ## xName > ## Name
    Rabi'-ulAwwal > Rabi'-ul-Awwal
    Ibn AbI Hatim > Ibn Abi Hatim
    lbn > Ibn
    bin Ub\`ai > bin Ubai
    clear]y > clearly
    gradual]y > gradually
    a]so > also
    p!ace > place
    The s urah > The surah
    mistake of mine7 > mistake of mine?
    their 1large > their large
    pp. 5l- 52 > pp. 51-52
    be Allah'> peace > be Allah's peace
    Revelation Was resumed > Revelation was resumed
    Surah Were revealed:In these he Was for > Surah were revealed: In these he was for
    man Is conscious > man is conscious
    Himself and All the > Himself and all the
    Allah In any case > Allah in any case
    mischief They told > mischief. They told
    the Quran In connection > the Quran in connection
    evil ends In the > evil ends. In the
    creation.without any > creation without any
    of of the > of the
    the the Muslims > that the Muslims
    the the jinn > the jinn
    understand understand > understand
    engaged in in the > engaged in the
    whom be be peace > whom be peace
    evil consequences. befell > evil consequences befell
    their condition. had > their condition had
    their subject. matter > their subject matter
    in your Lord. why didn't > in your Lord. Why didn't
    Quraizah. and they > Quraizah, and they
    who. ever he be > whoever he be
    responsibility. and not > responsibility, and not
    robbery. murder, etc. > robbery, murder, etc.
    of worship? they > of worship? They
    have been. spent > have been spent
    loves. those who > loves those who
    First. in Madinah > First, in Madinah
    hearing; you. might > hearing; you might
    Have you. not > Have you not
    waiting. period > waiting period
    community. which > community, which
    His creation. they > His creation, they
    elegant. and pithy > elegant and pithy
    the pagans. of Quraish > the pagans of Quraish
    Divine Word. which > Divine Word, which
    kinds of men. those > kinds of men: those
    Holy Prophet. . > Holy Prophet.
    derision,, > derision,
    other people,. That > other people. That
    followed them., This > followed them. This
    ie., refutation > i.e., refutation
    ignorance, ,to > ignorance, to
    how long ,it > how long, it
    Al-Araf: 27,, it > Al-Araf: 27, it
    minor errors.'' . > minor errors."
    in A. H. 5.. Therefore > in A. H. 5. Therefore
    slander?......Were it > slander? ... Were it
    viz."If > viz. "If
    Nasa'i :Al-Bauth > Nasa'i: Al-Bauth
""")
INTROS = [(re.compile(p), new) for p, new in (
    (r"\\?`", "'"),                                                                            # "Shu\\`aib"
    (r"(?<=[A-Za-z0-9)'’\]])(?<!\. \.) +(?=[;,.](?:\s|$))", ""),                                    # "Islam ; on"
    (r"\bi\. e\.", "i.e."), (r"(?<=[a-z])- (?=[A-Z])", "-"),                                   # "Al- Madinah"
    (r"(?<=[a-z]{2})[.,:;?!](?=[A-Za-z]{2})", r"\g<0> "), (r"(?<=[a-z]{2}:)(?=\"[A-Z])", " "),    # "novel?Look"
    (r"(?<=[a-z][.,?!]\")(?=[A-Z][a-z]|I )", " "), (r"(?<=[a-z])\((?=[A-Za-z]{2})", " ("), (r"(?<=[a-z]['.])(?=\([A-Z][a-z])", " "),
    (r"\*\*Proving\*\*Tawḥīd \*\*\(Monotheism\):\*\*", "**Proving Tawḥīd (Monotheism):** "),
    (r"(?<=:\*\*)(?=[^\s*])", " "), (r"(?<=of the surah\*\*)(?=is )", " "))]


def phrases(words):
    """One pattern for a whole table. What begins or ends with a letter is a whole word."""
    edge = lambda word: (r"(?<![A-Za-z0-9])" if word[0].isalnum() else "") + re.escape(word) + (r"(?![A-Za-z0-9])" if word[-1].isalnum() else "")
    return re.compile("|".join(map(edge, sorted(words, key=len, reverse=True))))


def split(match):
    at, out = 0, []
    for word in LOWER[match[0].lower()].split():
        out.append(match[0][at:at + len(word)])
        at += len(word)
    return " ".join(out)


LOWER = {glued.lower(): words for glued, words in JOINED.items()}
MISSPELT = json.loads((ROOT / "Scripts/tafsir_english_misspelt.json").read_text(encoding="utf-8"))
KATHIR.update(MISSPELT["ibn-kathir"])
MAARIF.update(MISSPELT["maarif"])
INTRO.update(MISSPELT["introductions"])
TAZKIRUL = MISSPELT["tazkirul"]
LAST = re.compile(r"(?<=[A-Za-z)'\"][,.]) [A-Za-z] ?(?=\n\n|$)")                                    # "Allah says, s"
ZERO = re.compile(r"(?<![\w.,:\-/])0(?:\\\.)?(?=[ !'] ?[A-Za-z`'])")                                  # "0 believers, fear Allah"
HYPHENED = set(MISSPELT["hyphens"].split())
HYPHEN = re.compile(r"(?<![A-Za-z'’`\-])[A-Za-z]+-[A-Za-z]+(?![A-Za-z'’`\-])")
# Words cut at the apostrophe: "Allah Ta` ala", "the Holy Qur’ an", "Ibn ` Abbas", "al-` Ilm". A mark that opens a word or a
# quotation never has a gap after it. Inside a word it could also be a quotation that ends there ("` hamm' or"), so what
# follows is on the list, or the two halves are.
GAPS = MISSPELT["gaps"]
TAILS, PAIRS = set(GAPS["tails"].split()), {tuple(pair.split()) for pair in GAPS["pairs"].split(" | ")}
AYN_LAST = re.compile(r"\b(Ruku|Khushu) (رکوع|خشوع) ` (?=[a-z])")                                     # "Ruku رکوع ` means"
OPENS = re.compile(r"(?:(?<=[\s(\[\"“'‘’,.:;\-/])|(?<=[\u0600-\u06ff])|^)` (?=[A-Za-z])|(?<=-)’ (?=[A-Z])", re.M)
CUT = re.compile(r"(?<![A-Za-z])([A-Za-z]+)([`’]) (?=([a-z]+))")
BARE = re.compile(rf"(?<![A-Za-z'’`])({'|'.join(GAPS['bare'])})(?![A-Za-z'’`])")


def closed(text):
    text = OPENS.sub(lambda m: m[0][0], AYN_LAST.sub(r"\1` \2 ", text))
    text = CUT.sub(lambda m: m[1] + m[2] + ("" if m[3] in TAILS or (m[1], m[3]) in PAIRS else " "), text)
    return replaced(GAPS["after"], BARE.sub(lambda m: GAPS["bare"][m[1]], text))


# ---------------------------------------------------------------- Arabic typed with Urdu letters

# Maarif's Arabic was typed on an Urdu keyboard: ک ی ہ ۃ ھ stand for ك ي ه ة ه ("علیہ السلام"). The mushaf's face has none of
# them and draws a white disc for each, a search for the Arabic word finds nothing, and a quoted ayah is not known for one.
# A Persian or Urdu line of verse keeps its letters; the app draws it in the system's face (`QuranicInline.isUrduLetter`).
LETTERS = MISSPELT["letters"]
MAQSURAH, TA = set(LETTERS["alif_maqsurah"].split()), set(LETTERS["ta_marbutah"].split())
TA_ALONE = TA | set(LETTERS["ta_marbutah_alone"].split())
ARABIC = "\u0610-\u061a\u0620-\u065f\u066e-\u06d3\u06d5-\u06ed\u06fa-\u06ff\u0750-\u077f\u200c\u200d"
VOWELS = "\u064b-\u065f\u0670"
RUN = re.compile(f"[{ARABIC}](?:[{ARABIC} ،؛؟.!:ﷺ,\"'()\\[\\]\u06d4\\d-]*[{ARABIC}\u06d4])?")
LETTER_WORD = re.compile(f"[{ARABIC}]+")
FOREIGN, URDU = re.compile("[یہکۃھۂ]"), re.compile("[گٹڈڑچپںژے]")
SENTENCE_OF_ARABIC = re.compile("(?:^|[ ،.])(?:قال|رسول|عن|اِن|ان|من|الا|لا|ولا|علیہ|الیہ|فی|اِذا|ما)(?= )")
SAME = str.maketrans({"ک": "ك", "ہ": "ه", "ھ": "ه", "ۂ": "ه", "ۃ": "ة"})
ALI = re.compile("(?<![\u0600-\u06ff])((?:عن|بن|ابن|ابی|ابو|یا|وعن|قال|سیدنا|حضرت) )علی(?![\u0600-\u06ff])|(?<![\u0600-\u06ff])()علی(?= (?:ؓ|بن |ابن |رضی|کرم))")
# "شیٔ" is شيء; elsewhere a ya under a hamza is only its seat (قایٔم, قائم).
HAMZA = re.compile(f"((?:^|[^\u0621-\u064aیہکۃھ])[{VOWELS}ابوفلﻻلَّا]*(?:ش|بر|بَر|خط|خَط|خَطِ|الس|س)[{VOWELS}]*)یٔ")
PROPHETS_SIGN = re.compile(r"(?<=Prophet )ؓ(?: عن[ہھ]م)?")
SIGN_AND_WORD = re.compile("ؓ عن[ہھ](?:ما|م|ا|ن)?(?![\u0600-\u06ff])")


def last_ya(word, bare):
    """ي or ى for the ی a word ends in."""
    before, after = re.search(f"([{VOWELS}]*)ی([{VOWELS}]*)$", word).groups()
    if "\u0670" in before + after:
        return "ى"
    if re.search("[\u064e-\u0651]", after) or "\u0650" in before:
        return "ي"
    if "\u064e" in before:
        return "ى"
    return "ى" if bare[:-1] + "ى" in MAQSURAH else "ي"


def arabic_word(word, alone):
    if not FOREIGN.search(word):
        return word
    word = HAMZA.sub("\\1\u064a\u0626", re.sub("\u06cc([\u064e-\u0652]+)\u0654", "\u064a\\1\u0626", word))                # سَ\u06ccِّٔۃ
    word = re.sub("(?:\u064a\u0626|\u06cc\u0654)$", "\u064a\u0621", word).replace("\u06cc\u0654", "\u0626").translate(SAME)      # شیٔ, فَیٔ
    word = re.sub(f"ی(?=[{VOWELS}]*[\u0621-\u064aی])", "ي", word)
    bare = re.sub(f"[{VOWELS}\u0640]", "", word)
    if bare.endswith("ی"):
        at = word.rindex("ی")
        word = word[:at] + last_ya(word, bare) + word[at + 1:]
        word = re.sub("\u0670ى$", "ى\u0670", word)                                                 # عَلٰی, عَلَىٰ
    elif bare.endswith("ه") and bare in (TA_ALONE if alone else TA):
        at = word.rindex("ه")
        word = word[:at] + "ة" + word[at + 1:]
    return word


def arabic_run(match):
    run = match[0]
    if URDU.search(run) and len(SENTENCE_OF_ARABIC.findall(run)) < 2:
        return run
    run = ALI.sub(lambda m: (m[1] or "") + "علي", run)
    alone = len(LETTER_WORD.findall(run)) == 1
    return LETTER_WORD.sub(lambda m: arabic_word(m[0], alone), run).replace("\u06d4", ".")


def arabic_letters(text):
    text = SIGN_AND_WORD.sub("ؓ", PROPHETS_SIGN.sub("ﷺ", replaced(LETTERS["phrases"], text)))
    return RUN.sub(arabic_run, text).replace("\u06eb", "")                                       # the pause at 83:14 and 75:27


TABLES = {"en-tafsir-ibn-kathir": KATHIR, "en-tafsir-maarif-ul-quran": MAARIF, "en-tafsir-tazkirul-quran": TAZKIRUL}


def replaced(words, text):
    """The table's words replaced. Only those that stand in the text are looked for: one pattern of a thousand is slow."""
    here = [word for word in words if word in text]
    return phrases(here).sub(lambda m: words[m[0]], text) if here else text


# ---------------------------------------------------------------- a stretch said twice

# Some pages were put together from two halves that overlap: the first runs on into a jumbled paragraph, then the text starts
# again further back and goes on properly (74:38, 93:1, 11:103). What repeats is dropped, and only when every word of it still
# stands on the page. An ayah quoted twice with its translation is no such thing, and stays.
WORD = re.compile(r"[^\W\d_]+")
MARKS = re.compile("[\u0610-\u061a\u064b-\u065f\u0670\u06d6-\u06ed\u0640]")


def words_of(text):
    return [word.lower() for word in WORD.findall(MARKS.sub("", text))]


def lost(gone, kept):
    """How many words of the dropped paragraphs no run of five words in the rest of the page has."""
    kept, gone = words_of(kept), words_of(gone)
    have, found = {tuple(kept[at:at + 5]) for at in range(len(kept) - 4)}, [False] * len(gone)
    for at in range(len(gone) - 4):
        if tuple(gone[at:at + 5]) in have:
            found[at:at + 5] = [True] * 5
    return found.count(False)


def twice(paragraphs):
    """The longest stretch said twice: its letters, where it stands first, how many paragraphs, where it stands again."""
    said, best = [" ".join(words_of(paragraph)) for paragraph in paragraphs], None
    for again in range(1, len(said)):
        for first in range(again):
            if not said[again] or said[first] != said[again]:
                continue
            count = 0
            while again + count < len(said) and first + count < again and said[first + count] == said[again + count]:
                count += 1
            letters = sum(len(re.findall("[A-Za-z]", paragraphs[again + at])) for at in range(count))
            if letters >= 110 and (best is None or letters > best[0]):
                best = letters, first, count, again
    return best


def said_once(text):
    paragraphs = text.split("\n\n")
    while (stretch := twice(paragraphs)):
        letters, first, count, again = stretch
        start, end = first + count, again + count
        if lost("\n\n".join(paragraphs[start:end]), "\n\n".join(paragraphs[:start] + paragraphs[end:])) > 12:
            if letters < 600 and not (letters > 170 and paragraphs[again][:1] == "("):       # what stands between is the tafsir's own
                break
            start = again
        paragraphs = paragraphs[:start] + paragraphs[end:]
    return "\n\n".join(paragraphs)


def corrected(slug, text):
    words = TABLES[slug]
    if REPEAT in text:
        text, again = text.split(REPEAT)
        assert again[:400] in text, "the page after REPEAT is not a repetition"
    text = said_once(text)
    if words is KATHIR:
        for old, new in RUN_ON:
            text = old.sub(new, text)
    text = replaced(words, text)
    if words is TAZKIRUL:
        return text
    if words is KATHIR:
        text = LAST.sub("", STRAY.sub("", text))
    else:
        text = ZERO.sub("O", text)
        text = HYPHEN.sub(lambda m: m[0].replace("-", "") if m[0].lower() in HYPHENED else m[0], text)
        for old, new in ELL:
            text = old.sub(new, text)
        text = replaced(MISSPELT["again"], closed(text))
    text = SALUTE.sub(r"\1 ﷺ", text)
    text = STOP.sub(lambda m: STOPS[m[0]], COLON.sub(":", COMMA.sub(", ", text)))
    text = SENTENCE.sub(" ", JOINT.sub(split, text))
    return arabic_letters(text) if words is MAARIF else questions.asked(text)


def rewritten(slug, pack, show=False):
    """Every passage corrected, in place; how many changed."""
    changed = 0
    for block in pack.blocks:
        cursor, out, slot = rp.Cursor(block["raw"]), b"", 0
        while cursor.remaining >= 5:
            flags = cursor.u8()
            out += bytes([flags]) + (rp.string_field(bytes_of(cursor.string())) if flags & 1 else b"")
            old = bytes_of(cursor.string()).decode("utf-8")
            new = corrected(slug, old)
            assert corrected(slug, new) == new, (slug, block["first"] + slot)
            if new != old:
                changed += 1
                if show:
                    tell(block["first"] + slot, old, new)
            out += rp.string_field(new.encode("utf-8"))
            slot += 1
        assert cursor.remaining == 0, "bytes left over"
        block["raw"] = out
    return changed



def introduced(text):
    text = replaced(INTRO, text)
    for old, new in INTROS:
        text = old.sub(new, text)
    return text


def introductions(check, show):
    """The English introductions corrected; how many changed. The Arabic ones are left alone."""
    from tafsir_quran_words import INFO, INFO_PACK
    was = INFO_PACK.read_bytes()
    pack, changed = rp.Qpk(was, INFO), 0
    cursors, raws = [rp.Cursor(block["raw"]) for block in pack.blocks], [bytearray() for _ in pack.blocks]
    for surah, names, block in pack.entries:
        for name in names:
            old = bytes_of(cursors[block].string()).decode("utf-8")
            new = introduced(old) if bytes_of(name).isascii() else old
            assert introduced(new) == new or new == old, (surah, name)
            if new != old:
                changed += 1
                if show:
                    tell(surah, old, new)
            raws[block] += rp.string_field(new.encode("utf-8"))
    print(INTRO_PACK, changed, "introductions", flush=True)
    if changed and not check and not show:
        for block, cursor, raw in zip(pack.blocks, cursors, raws):
            assert cursor.remaining == 0
            block["raw"] = bytes(raw)
        data = pack.serialize()
        INFO_PACK.write_bytes(data)
        rp.update_manifest(INFO_PACK, data, len(pack.blocks), json.loads((INFO_PACK.parent / "manifest.json").read_text()).get("blockTargetBytes"))
    return changed

def bytes_of(value):
    return value.encode("utf-8") if isinstance(value, str) else bytes(value)


def tell(number, old, new):
    import difflib
    a, b = re.findall(r"\s+|\S+", old), re.findall(r"\s+|\S+", new)
    for op, i, j, x, y in difflib.SequenceMatcher(None, a, b, autojunk=False).get_opcodes():
        if op != "equal":
            print(number, repr("".join(a[max(0, i - 4):j + 4])[:260]), "=>", repr("".join(b[max(0, x - 4):y + 4])[:260]))


def main():
    late = []
    for slug in TABLES:
        path = TAFSIR / f"{slug}.tpk"
        was = path.read_bytes()
        pack = rp.Tpk(was)
        changed = rewritten(slug, pack, "--show" in sys.argv)
        print(slug, changed, "passages", flush=True)
        if not changed:
            continue
        late.append(slug)
        if "--check" in sys.argv or "--show" in sys.argv:
            continue
        data = pack.serialize()
        again, before = rp.Tpk(data).passages(), rp.Tpk(was).passages()
        assert [p[:3] for p in again] == [p[:3] for p in before]
        path.write_bytes(data)
    packs = len(late)
    if introductions("--check" in sys.argv, "--show" in sys.argv):
        late.append(INTRO_PACK)
    if "--check" in sys.argv:
        print("up to date" if not late else f"NOT up to date: {late}")
        sys.exit(1 if late else 0)
    if packs and "--show" not in sys.argv:
        manifest = json.loads(MANIFEST.read_text())
        for entry in manifest["packs"]:
            data = (TAFSIR / entry["file"]).read_bytes()
            entry["sha256"], entry["bytes"] = hashlib.sha256(data).hexdigest(), len(data)
        manifest["totalBytes"] = sum(entry["bytes"] for entry in manifest["packs"])
        MANIFEST.write_text(json.dumps(manifest, ensure_ascii=False, indent=2) + "\n")


if __name__ == "__main__":
    main()
