#!/usr/bin/env python3
"""The compilers' chapter headings (abwab) over the hadiths of nine books. Writes
Resources/Data/Hadith/HadithChapterHeadings.bin.lzfse and UnitTests/HadithChapterHeadingSamples.swift.

    python3 Scripts/build_hadith_chapter_headings.py [path/to/Hadith-JSON-Engine]   # default: ../Hadith-JSON-Engine
    python3 Scripts/build_hadith_chapter_headings.py --stats     # counts and every hand fix used, writes nothing
    python3 Scripts/build_hadith_chapter_headings.py --check     # fails when the shipped file is stale

WHY (Abu, 2026-12-13: "Should we include chapter headings?", then "I'm sure go ahead"). A book's chapters in
the app are its kitabs ("Belief"). Inside each, the compilers divide again into abwab: al-Bukhari's "How the
Divine Revelation started", often opened by a verse or a Companion's saying, and some holding no hadith at
all. The engine has carried them since 2026-12-01 (db/babs/, built from sunnah.com, engine docs/14), and
the app never read them. Bulugh al-Maram is left out: its 21 headings cover a fifth of the book.

WHAT IS TAKEN AS IT IS: the headings' order, their Arabic and English, al-Bukhari's opening words
(`introArabic`/`introEnglish`) and the rare closing notes (`endingArabic`/`endingEnglish`).

WHAT IS FIXED HERE, by hand, each fix required to match exactly once (the build stops otherwise, so a fix
the engine makes itself shows up as an unused entry rather than a silent no-op):
- `MOVES`: rows sunnah.com files under the wrong heading. Its al-Bukhari Tafsir puts the six hadiths of
  Surat Maryam (4730 to 4735) under al-Kahf's headings 1 to 6 (both surahs number them 1 up), and 4727 and
  4728 one heading late; Maryam's own six headings are in the file with no hadith. Each row goes back
  under the heading whose verse it explains.
- `CUT`: English headings sunnah.com stores cut off mid-word (most of them an-Nasa'i's and Ibn Majah's, at
  88 or 100 characters: "And The Stern Warning Concer"), finished from the Arabic; one of Riyad
  as-Salihin's, stored twice over; and three that say something else than their Arabic.
- `TRANSLATED`: headings with no English at all (thirteen of at-Tirmidhi's Book of Al-Qadar among them),
  translated here from the Arabic, in each book's own English style.
- `TYPOS`: misspellings in the English, whole words only ("virute", "Recieve", "Ramdan").
- A heading whose Arabic is "باب" alone (with stray brackets: "باب ) )") reads "Chapter" in English when
  sunnah.com gives none, or only "CHAPTER" / "CHAPER". sunnah.com's untitled placeholders for the
  hadiths before a kitab's first heading (Muslim's number 0, "باب { ...}", empty titles) are dropped: those
  hadiths stand under no heading. A heading that repeats the one before it word for word stays a heading
  of its own: the books do repeat a title (al-Bukhari's "Accepting a gift", bab 6 and bab 7; an-Nasa'i's
  "Another version", one per version).

WHERE A HEADING STANDS: above the first hadith it holds, in the pack's own row order. A heading with no
hadith stands with the next heading of the same kitab, above that one's first hadith (so al-Bukhari's
Book of Faith opens on two headings over hadith 8: "Islam is based on five", which holds no hadith and
carries his words "belief is both saying and acting", then "Your invocation means your faith"). A row
belongs to the last heading above it in its chapter: what the reader sees. A closing note stands after
the last hadith of its heading.

THE FILE (little endian), read by HadithChapterHeadings.swift:
  "HCH1", u8 books, then per book: u8 slug length + slug, u32 rows, u32 headings, u32 anchors,
      u32 footers, u32 where the book's block starts
  a book's block:
      rows x u16      the heading a row belongs to (65535: none)
      anchors x (u32 row, u16 first heading, u16 count)    the headings standing above a row, in order
      footers x (u32 row, u16 heading, u16 kind)           after that row: kind 0 the heading's closing
                                                           note, kind 1 the whole heading (one with no
                                                           hadith that closes its kitab)
      (headings + 1) x u32   where each heading's strings start, from the strings' start
      the strings: per heading six of (u16 length + UTF-8): Arabic, English, opening Arabic, opening
      English, closing Arabic, closing English ("" when it has none)

Rerun after any .hpk rebuild (rows are the packs' own order) or any change to the engine's db/babs/.
"""
import json
import re
import struct
import sys
import unicodedata
from collections import Counter
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "Scripts"))
from islam_packs import Hadith  # noqa: E402
import compress_shipped as shipped  # noqa: E402

ARGS = [a for a in sys.argv[1:] if not a.startswith("-")]
ENGINE = Path(ARGS[0]).resolve() if ARGS else ROOT.parent / "Hadith-JSON-Engine"
OUT = ROOT / "Resources/Data/Hadith/HadithChapterHeadings.bin"
SAMPLES = ROOT / "UnitTests/HadithChapterHeadingSamples.swift"

BOOKS = ["bukhari", "muslim", "nasai", "abudawud", "tirmidhi", "ibnmajah", "riyad_assalihin",
         "mishkat_almasabih", "aladab_almufrad"]

# (book, citation) -> words of the Arabic heading the row belongs under (harakat off), in the same kitab.
MOVES = {
    ("bukhari", "4727"): "فلما جاوزا قال لفتاه",
    ("bukhari", "4728"): "قل هل ننبئكم بالأخسرين",
    ("bukhari", "4730"): "وأنذرهم يوم الحسرة",
    ("bukhari", "4731"): "وما نتنزل إلا بأمر",
    ("bukhari", "4732"): "أفرأيت الذي كفر بآياتنا",
    ("bukhari", "4733"): "أطلع الغيب",
    ("bukhari", "4734"): "كلا سنكتب ما يقول",
    ("bukhari", "4735"): "ونرثه ما يقول",
}

# (book, the English as sunnah.com cuts it, or gets wrong) -> the whole heading, from its Arabic.
CUT = {
    ("nasai", "What Is To Be Said When The Mu'adhdhin Says Hayya 'Alas-Salah, Hayya 'Alal-Falah (Come to Prayer; Co"):
        "What Is To Be Said When The Mu'adhdhin Says Hayya 'Alas-Salah, Hayya 'Alal-Falah (Come to Prayer; Come to Success)",
    ("nasai", 'The Interpretation of the saying of Allah, The Mighty and Sublime: And Indeed, "We have'):
        'The Interpretation of the saying of Allah, The Mighty and Sublime: "And indeed, We have bestowed upon you seven of Al-Mathani and the Grand Quran"',
    ("nasai", "Reciting Umm Al-Quran (Al Fatihah) behind the imam in rak'ahs where the imam recites out"):
        "Reciting Umm Al-Quran (Al Fatihah) behind the imam in rak'ahs where the imam recites out loud",
    ("nasai", "The interpretation of the saying of Allah, the Mighty and Sublime: So, when the Quran is"):
        'The interpretation of the saying of Allah, the Mighty and Sublime: "So, when the Quran is recited, listen to it, and be silent that you may receive mercy"',
    ("nasai", 'The saying of Allah, the Mighty and Sublime: "And offer your salah (prayer) neither alou'):
        'The saying of Allah, the Mighty and Sublime: "And offer your salah (prayer) neither aloud nor in a low voice"',
    ("nasai", "What a person should do if he stands up after two rak'ahs and forgets to say the tashahh"):
        "What a person should do if he stands up after two rak'ahs and forgets to say the tashahhud",
    ("nasai", "What should a person do if he says the taslim following two rak'ahs by mistake and then"):
        "What should a person do if he says the taslim following two rak'ahs by mistake and then speaks",
    ("nasai", "Clenching two of the fingers of the right hand and making a circle with the middle finge"):
        "Clenching two of the fingers of the right hand and making a circle with the middle finger and the thumb",
    ("nasai", "The command to recite the Al-Mu'awwidhat after saying the taslim at the end of the praye"):
        "The command to recite the Al-Mu'awwidhat after saying the taslim at the end of the prayer",
    ("nasai", "Making A Thrice-Divorced Woman Lawful (To Return To Her First Husband) And The Marriage That Makes T"):
        "Making A Thrice-Divorced Woman Lawful (To Return To Her First Husband) And The Marriage That Makes Her Lawful",
    ("nasai", "Making A Thrice-Divorced Woman Lawful (To Return To Her First Husband), And The Stern Warning Concer"):
        "Making A Thrice-Divorced Woman Lawful (To Return To Her First Husband), And The Stern Warning Concerning That",
    ("nasai", 'Meaning Of The Saying Of Allah, The Mighty And Sublime: "O Prophet! Why Do You Forbid (For Yourself)'):
        'Meaning Of The Saying Of Allah, The Mighty And Sublime: "O Prophet! Why Do You Forbid (For Yourself) That Which Allah Has Allowed To You"',
    ("nasai", "The Command To Place The Hand Over The Mouth Of The Two Who Are Engaging In Li'an When They Utter Th"):
        "The Command To Place The Hand Over The Mouth Of The Two Who Are Engaging In Li'an When They Utter The Fifth Testimony",
    ("nasai", "The Woman Whose Husband Has Died Staying In Her House Until It Becomes Permissible For Her To Remarr"):
        "The Woman Whose Husband Has Died Staying In Her House Until It Becomes Permissible For Her To Remarry",
    ("nasai", "Abrogation Of Maintenance And Residence For The Widow, Which Are Replaced By The Share Of Inheritanc"):
        "Abrogation Of Maintenance And Residence For The Widow, Which Are Replaced By The Share Of Inheritance Ordained For Her",
    ("nasai", "Endowments: How The Endowment Is To Be Recorded, And Mentioning The Differences Reported From Ibn 'A"):
        "Endowments: How The Endowment Is To Be Recorded, And Mentioning The Differences Reported From Ibn 'Awn In The Narration Of Ibn 'Umar About It",
    ("nasai", "Paying Off Debts Before Distributing Inheritance And Mentioning The Difference In The Wordings Of Th"):
        "Paying Off Debts Before Distributing Inheritance And Mentioning The Difference In The Wordings Of The Narrators Of The Narration Of Jabir About It",
    ("nasai", "A Father Taking Back That Which He Gave To His Son, And Mentioning The Varying Reports Of The Narrat"):
        "A Father Taking Back That Which He Gave To His Son, And Mentioning The Varying Reports Of The Narrators Concerning That",
    ("nasai", "Mentioning The Different Reports Narrated From Abu Salamah By Yahya Bin Abi Kathir And Muhammad Bin"):
        "Mentioning The Different Reports Narrated From Abu Salamah By Yahya Bin Abi Kathir And Muhammad Bin 'Amr",
    ("nasai", "What Is The Requirement Upon One Who Made A Vow That Something Would Be Obligatory For Him, Then He"):
        "What Is The Requirement Upon One Who Made A Vow That Something Would Be Obligatory For Him, Then He Was Unable To Do It",
    ("nasai", "The Gravest of Sins, and the Differences that Yahya and 'Abdur-Rahman Narrated from Sufya"):
        "The Gravest of Sins, and the Differences that Yahya and 'Abdur-Rahman Narrated from Sufyan in the Hadith of Wasil from Abu Wa'il from 'Abdullah",
    ("nasai", "Killing One Who Splits Away from the Jama'ah (Main Body of Muslims) and Mentioning the Di"):
        "Killing One Who Splits Away from the Jama'ah (Main Body of Muslims) and Mentioning the Differences Reported from Ziyad bin 'Ilaqah from 'Arfajah",
    ("nasai", 'The Meaning of the Saying of Allah, the Mighty and Sublime: "The Recompense of Those Who'):
        'The Meaning of the Saying of Allah, the Mighty and Sublime: "The Recompense of Those Who Wage War Against Allah and His Messenger...", About Whom It Was Revealed, and Mentioning the Different Wordings of the Narrators of the Narration of Anas bin Malik',
    ("nasai", "Mentioning the Differences Reported by Talhah bin Musarrif and Mu'awiyah bin Salih from Y"):
        "Mentioning the Differences Reported by Talhah bin Musarrif and Mu'awiyah bin Salih from Yahya bin Sa'id in This Hadith",
    ("nasai", "Mentioning The Obligation Of The Who Gives His Pledge To A Ruler, And Gives The Grasp Of"):
        "Mentioning The Obligation Of The One Who Gives His Pledge To A Ruler, And Gives The Grasp Of His Hand And The Fruit Of His Heart",
    ("nasai", 'The Saying Of Allah, The Most High: "And those of you (Muslims) who are in authority'):
        'The Saying Of Allah, The Most High: "And those of you (Muslims) who are in authority"',
    ("nasai", 'Interpreting the Saying of Allah, The Mighty and Sublime: "The Bedouins say: We believe,'):
        'Interpreting the Saying of Allah, The Mighty and Sublime: "The Bedouins say: We believe. Say: You believe not, but say: We have surrendered"',
    ("nasai", "Clear Prohibition of Drinking Nabidh Made of Two Things Mixed Together, Relies Upon the C"):
        "Clear Prohibition of Drinking Nabidh Made of Two Things Mixed Together, Relies Upon the Clarification About Unripe Dates and Dried Dates",
    ("nasai", "Mentioning the Reason Why These Mixtures are Forbidden, Which is That One of Them is Mor"):
        "Mentioning the Reason Why These Mixtures are Forbidden, Which is That One of Them is Made Stronger by the Other",
    ("nasai", "Concession Allowing Soaking of Al-Busr on Their Own, and Drinking it Before it Changes i"):
        "Concession Allowing Soaking of Al-Busr on Their Own, and Drinking it Before it Changes in its Fadikh",
    ("nasai", 'Interpretation of the Saying of Allah the Most High: "And From the Fruits of Date Palms'):
        'Interpretation of the Saying of Allah the Most High: "And From the Fruits of Date Palms and Grapes, You Derive Strong Drink and a Goodly Provision"',
    ("nasai", "Mentioning the Prohibition of Nabidh Made in Ad-Dubba' (Gourds), An-Naqir, Al-Muqayyar a"):
        "Mentioning the Prohibition of Nabidh Made in Ad-Dubba' (Gourds), An-Naqir, Al-Muqayyar and Al-Hantam",
    ("nasai", "Humiliation and Painful Torment that Allah, the Mighty and Sublime, has Prepared for the"):
        "Humiliation and Painful Torment that Allah, the Mighty and Sublime, has Prepared for the One Who Drinks Intoxicants",
    ("nasai", "What Kind of Thickened Grape Juice is Permissible to Drink and What Kind is Not Permitte"):
        "What Kind of Thickened Grape Juice is Permissible to Drink and What Kind is Not Permitted",
    ("ibnmajah", "The Prohibition Of Sleeping Before The 'Isha' prayer And Engaging In Conversation After"):
        "The Prohibition Of Sleeping Before The 'Isha' prayer And Engaging In Conversation After It",
    ("ibnmajah", "Prohibition Of The Price (Given) to A Prostitute, The Payment Made To A Soothsayer And St"):
        "Prohibition Of The Price Of A Dog, The Price (Given) To A Prostitute, The Payment Made To A Soothsayer And Stud Fees",
    ("ibnmajah", "“A Man Is Not To Undersell The Sale Of His Brother, Nor Is He To Try To Out-Haggle His B"):
        "“A Man Is Not To Undersell The Sale Of His Brother, Nor Is He To Try To Out-Haggle His Brother”",
    ("ibnmajah", "The Two Parties To A Transaction Have The Choice (Of Annulling It) So Long As They Have"):
        "The Two Parties To A Transaction Have The Choice (Of Annulling It) So Long As They Have Not Separated",
    ("ibnmajah", "The Prohibition Of Selling What Is Not With You, And From Profiting On What You Do Not P"):
        "The Prohibition Of Selling What Is Not With You, And From Profiting On What You Do Not Bear The Risk Of",
    ("ibnmajah", "If Two Authorized Persons Make A Sale, Then The First Transaction Is The One That Is Val"):
        "If Two Authorized Persons Make A Sale, Then The First Transaction Is The One That Is Valid",
    ("ibnmajah", "Prohibition Of Buying What Is In The Wombs And Udders Of Cattle, And Whatever A Diver Is"):
        "Prohibition Of Buying What Is In The Wombs And Udders Of Cattle, And Whatever A Diver Brings Up In One Dive",
    ("ibnmajah", "What Was Narrated Concerning One Who Sells A Pollinated Palm Tree Or A Slave Who Has Wea"):
        "What Was Narrated Concerning One Who Sells A Pollinated Palm Tree Or A Slave Who Has Wealth",
    ("ibnmajah", "One Who Passes By The Livestock (Of Some People) Or A Garden - Can He Take Something Fro"):
        "One Who Passes By The Livestock (Of Some People) Or A Garden: Can He Take Something From It?",
    ("ibnmajah", "The Burden Of Proof Rests With The Plaintiff And An Oath Is Required From The One The Cla"):
        "The Burden Of Proof Rests With The Plaintiff And An Oath Is Required From The One The Claim Is Made Against",
    ("ibnmajah", "A Person Who Has Something Stolen, And He Finds It In The Possession Of A Man Who Bought"):
        "A Person Who Has Something Stolen, And He Finds It In The Possession Of A Man Who Bought It",
    ("ibnmajah", "If A Man Leaves Behind A Debt Or Children, Then Allah (SWT) And His Messenger Are Respon"):
        "If A Man Leaves Behind A Debt Or Children, Then Allah (SWT) And His Messenger Are Responsible",
    ("ibnmajah", "Three Things Which, If A Person Takes Out A Loan Because Of Them, Allah (SWT) Will Pay I"):
        "Three Things Which, If A Person Takes Out A Loan Because Of Them, Allah (SWT) Will Pay It Off For Him",
    ("ibnmajah", "A Man Who Draws A Bucket Of Water In Return For A Date And Stipulates That They Must Be G"):
        "A Man Who Draws A Bucket Of Water In Return For A Date And Stipulates That They Must Be Good, Firm Dates",
    ("ibnmajah", "Returning (the greeting of) peace to Ahludh-Dhimmah(Non Muslim living under the protectio"):
        "Returning (the greeting of) peace to Ahludh-Dhimmah (non-Muslims living under the protection of the Muslim state)",
    ("abudawud", "Regarding The Menstruating Women Who Entered Ihram For 'Umrah, But Then Caught The Time Of Hajj, So"):
        "Regarding The Menstruating Women Who Entered Ihram For 'Umrah, But Then Caught The Time Of Hajj",
    # Written twice over with no space between ("...Facing Death SentenceInstructing the Patient's...").
    ("riyad_assalihin", "Instructing the Patient's family to be kind to him - Consoling the Patients and showing kindness to one Facing Death SentenceInstructing the Patient's family to be kind to him - Consoling the Patients and showing kindness to one Facing Death Sentence"):
        "Instructing the Patient's family to be kind to him - Consoling the Patients and showing kindness to one Facing Death Sentence",
    # "ما يصلى إليه وفيه": what one prays toward, and in.
    ("tirmidhi", "What Has Been Related About What Is Disliked To Face While Performing Salat, Or To Perform Salat In"):
        "What Has Been Related About What It Is Disliked To Pray Toward, And To Pray In",
    # Wrong, not cut: "استحباب المؤاساة بفضول المال" carries the English of the heading after it.
    ("muslim", "It is recommended to mix provisions if they are few, and to share them out"):
        "It is recommended to help others with surplus wealth",
    # "من ختم على خادمه مخافة سوء الظن", twice more after bab 85: the English cut, and ختم read as
    # "finishes" (it is to seal); the second follows its hadiths, which count things out.
    ("aladab_almufrad", "Someone who finishes something for his slave, fearing"):
        "Someone who seals things away from his slave, fearing suspicion",
    ("aladab_almufrad", "Someone who counts things for his slave fearing"):
        "Someone who counts things out for his slave, fearing suspicion",
}

# (book, the Arabic with harakat off) -> English, for headings sunnah.com gives in Arabic only.
TRANSLATED = {
    ("bukhari", "{وقال رجل مؤمن من آل فرعون} إلى قوله: {مسرف كذاب}"):
        'The Statement of Allah: "And a believing man of Pharaoh\'s family said..." up to His Statement: "...a transgressor, a liar" (V.40:28)',
    ("bukhari", "باب: {وإذ قال موسى لقومه إن الله يأمركم أن تذبحوا بقرة} الآية"):
        'The Statement of Allah: "And (remember) when Musa (Moses) said to his people: Verily, Allah commands you that you slaughter a cow" (V.2:67)',
    ("bukhari", "باب: {إن قارون كان من قوم موسى} الآية"):
        'The Statement of Allah: "Verily, Qarun (Korah) was of Musa\'s (Moses) people..." (V.28:76)',
    ("bukhari", "باب: {أم حسبت أن أصحاب الكهف والرقيم}، الكهف الفتح في الجبل، والرقيم الكتاب. مرقوم مكتوب من الرقم {ربطنا على قلوبهم} ألهمناهم صبرا {شططا} إفراطا، الوصيد الفناء وجمعه وصائد ووصد، ويقال الوصيد الباب {مؤصدة} مطبقة، آصد الباب وأوصد {بعثناهم} أحييناهم {أزكى} أكثر ريعا. فضرب الله على آذانهم، فناموا {رجما بالغيب} لم يستبن."):
        'The Statement of Allah: "Do you think that the people of the Cave and the Inscription (Ar-Raqim)..." (V.18:9). '
        'Al-Kahf is an opening in a mountain, and ar-Raqim is the writing: marqum means written, from raqm. '
        '"We made their hearts firm": We inspired them with patience. "Shatata": going beyond all bounds. '
        'Al-Wasid is the courtyard, its plural wasa\'id and wusud, and al-wasid is also said to be the door; '
        '"mu\'sada" means shut, from asada and awsada the door. "We raised them up": We brought them back to life. '
        '"Azka": yielding more. So Allah sealed their ears and they slept. "Guessing at the unseen": it was not made clear',
    ("bukhari", "باب وكيل حفيظ ومحيط به"):
        '"Wakil" means a Guardian and One Who encompasses it',
    ("muslim", "باب استحباب خلط الأزواد إذا قلت والمؤاساة فيها"):
        "It is recommended to mix provisions if they are few, and to share them out",
    ("nasai", "باب ذكر الفضل في الطواف بالبيت"):
        "Mentioning The Virtue Of Tawaf Around The House",
    ("nasai", "باب الوضوء مما مست النار"):
        "Wudu' From What Has Been Touched By Fire",
    ("tirmidhi", "باب ما جاء في التشديد في الخوض في القدر"):
        "What Has Been Related About The Severity Of Delving Into Al-Qadar",
    ("tirmidhi", "باب ما جاء في حجاج آدم وموسى عليهما السلام"):
        "What Has Been Related About The Argument Between Adam And Musa, Peace Be Upon Them",
    ("tirmidhi", "باب ما جاء في الشقاء والسعادة"):
        "What Has Been Related About Wretchedness And Felicity",
    ("tirmidhi", "باب ما جاء أن الأعمال بالخواتيم"):
        "What Has Been Related That Deeds Are Judged By Their Endings",
    ("tirmidhi", "باب ما جاء كل مولود يولد على الفطرة"):
        "What Has Been Related That Every Child Is Born Upon The Fitrah",
    ("tirmidhi", "باب ما جاء لا يرد القدر إلا الدعاء"):
        "What Has Been Related That Nothing Repels The Decree Except Supplication",
    ("tirmidhi", "باب ما جاء أن القلوب بين أصبعى الرحمن"):
        "What Has Been Related That The Hearts Are Between Two Fingers Of Ar-Rahman",
    ("tirmidhi", "باب ما جاء أن الله كتب كتابا لأهل الجنة وأهل النار"):
        "What Has Been Related That Allah Wrote A Book For The People Of Paradise And The People Of The Fire",
    ("tirmidhi", "باب ما جاء لا عدوى ولا هامة ولا صفر"):
        "What Has Been Related About: \"There Is No 'Adwa, No Hamah And No Safar\"",
    ("tirmidhi", "باب ما جاء في الإيمان بالقدر خيره وشره"):
        "What Has Been Related About Faith In Al-Qadar, Its Good And Its Evil",
    ("tirmidhi", "باب ما جاء أن النفس تموت حيث ما كتب لها"):
        "What Has Been Related That A Soul Dies Where It Was Decreed For It",
    ("tirmidhi", "باب ما جاء لا ترد الرقى ولا الدواء من قدر الله شيئا"):
        "What Has Been Related That Ruqyah And Medicine Do Not Repel Anything Of Allah's Decree",
    ("tirmidhi", "باب ما جاء في القدرية"):
        "What Has Been Related About The Qadariyyah",
    ("tirmidhi", "باب ما جاء في الرضا بالقضاء"):
        "What Has Been Related About Contentment With The Decree",
    ("riyad_assalihin", "باب سنة المغرب بعدها وقبلها"):
        "Sunnah of the Maghrib Prayer, After It and Before It",
    ("riyad_assalihin", "باب بيان ما يجوز من الكذب"):
        "Lying That Is Permissible",
    ("riyad_assalihin", "باب جواز لعن أصحاب المعاصي غير المعينين"):
        "Permissibility of Cursing Wrongdoers Without Naming Anyone",
    ("mishkat_almasabih", "الفصل الأول"): "Section 1",
    ("mishkat_almasabih", "الفصل الثاني"): "Section 2",
    ("mishkat_almasabih", "الفصل الثالث"): "Section 3",
    ("mishkat_almasabih", "باب آداب التلاوة ودروس القرآن - الفصل الأول"):
        "The Etiquette of Reciting and Studying the Qur'an - Section 1",
    ("mishkat_almasabih", "باب آداب التلاوة ودروس القرآن - الفصل الثاني"):
        "The Etiquette of Reciting and Studying the Qur'an - Section 2",
    ("mishkat_almasabih", "باب آداب التلاوة ودروس القرآن - الفصل الثالث"):
        "The Etiquette of Reciting and Studying the Qur'an - Section 3",
    ("mishkat_almasabih", "باب اختلاف القراءات وجمع القرآن - الفصل الأول"):
        "The Different Readings and the Compiling of the Qur'an - Section 1",
    ("mishkat_almasabih", "باب اختلاف القراءات وجمع القرآن - الفصل الثاني"):
        "The Different Readings and the Compiling of the Qur'an - Section 2",
    ("mishkat_almasabih", "باب اختلاف القراءات وجمع القرآن - الفصل الثالث"):
        "The Different Readings and the Compiling of the Qur'an - Section 3",
    ("aladab_almufrad", "باب من ختم على خادمه مخافة سوء الظن"):
        "Sealing things away from one's servant for fear of suspicion",
}

# Misspellings in the English, whole words, case kept: a lowercase entry also fixes its capitalised form.
TYPOS = {
    "virute": "virtue", "recieve": "receive", "perfom": "perform", "perfoming": "performing",
    "concering": "concerning", "befor": "before", "prohibiton": "prohibition", "prohibtion": "prohibition",
    "defendent": "defendant", "Ramdan": "Ramadan", "ethe": "the", "ressurrection": "resurrection",
    "fallinginto": "falling into", "receivng": "receiving", "artsan": "artisan", "menstruatng": "menstruating",
    "directn": "direction", "manumision": "manumission", "prostrattion": "prostration", "alongwith": "along with",
    "jointproperty": "joint property", "witholds": "withholds", "withoholds": "withholds", "chosing": "choosing",
    "honouroable": "honourable", "superoirity": "superiority", "superiorty": "superiority",
    "explanantion": "explanation", "seavoyage": "sea voyage", "supprt": "support", "tracherous": "treacherous",
    "destory": "destroy", "gpspel": "gospel", "convenant": "covenant", "reltions": "relations",
    "laydown": "lay down", "vist": "visit", "visting": "visiting", "opthalmia": "ophthalmia", "neithr": "neither",
    "fulfiling": "fulfilling", "dsbelief": "disbelief", "spuses": "spouses", "receipient": "recipient",
    "permissibilty": "permissibility", "permissiblity": "permissibility", "preferrable": "preferable",
    "reommended": "recommended", "abrograted": "abrogated", "encourangement": "encouragement",
    "menstrauting": "menstruating", "persom": "person", "remembrace": "remembrance", "maintaing": "maintaining",
    "forhead": "forehead", "othre": "other", "childre": "children", "matyrs": "martyrs", "numbre": "number",
    "diffferences": "differences", "differneces": "differences", "wealath": "wealth", "waelth": "wealth",
    "womenm": "women", "therir": "their", "woiman": "woman", "somone": "someone", "someobe": "someone",
    "fornt": "front", "sancity": "sanctity", "circutis": "circuits", "stoniong": "stoning",
    "descandents": "descendants", "authroity": "authority", "fulifills": "fulfills", "ofg": "of",
    "seling": "selling", "silvder": "silver", "prohibitionof": "prohibition of",
    "traansferring": "transferring", "genereated": "generated", "evey": "every", "kepping": "keeping",
    "nullifes": "nullifies", "mentiong": "mentioning", "betwen": "between", "prostating": "prostrating",
    "leavig": "leaving", "firday": "Friday", "takbr": "Takbir", "locuts": "locusts", "batlle": "battle",
    "regrding": "regarding", "ragarding": "regarding", "idolates": "idolaters", "abhorrance": "abhorrence",
    "imprisioned": "imprisoned", "detachement": "detachment", "slaugthered": "slaughtered",
    "townpeople": "townspeople", "retum": "return", "tbe": "the", "beneficient": "beneficent",
    "prople": "people", "abou": "about", "afternoo": "afternoon", "FromQuraish": "From Quraish",
    "travelever": "traveler", "bismilllah": "Bismillah", "persmission": "permission",
    "permissiong": "permission", "seperating": "separating", "caprives": "captives", "repspected": "respected",
    "sayinig": "saying", "forsomething": "for something",
    "notfurnish": "not furnish", "overhis": "over his", "reasonand": "reason and",
    "allergorical": "allegorical", "dislikeness": "dislike", "whe": "when", "ight": "night",
    "Al-handulillah": "Al-hamdulillah", "perios": "period", "boty": "booty", "relining": "reclining",
    "kafirg": "kafir", "hs sght": "his sight", "vastaess": "vastness", "IBe": "Be", "herts": "hearts",
    "Jajj": "Hajj", "Crookd-Dnded": "Crooked-Ended", "thev": "they", "grantie": "granite",
    "inherity": "inherit", "thae": "the", "Aton": "On", "cipping": "clipping", "Deat": "Dead", "lbn": "Ibn",
    "Jibrll": "Jibril", "aout": "about", "lqamah": "Iqamah", "Al-AzIam": "Al-Azlam", "Al- Mi'rad": "Al-Mi'rad",
    "Al- Muttaqun": "Al-Muttaqun", "dat-palms": "date-palms", "alikum wa rah mat-ullah": "'alaikum wa rahmat-ullah",
    "(pbup)": "(ﷺ)",
}

BARE_ENGLISH = {"", "CHAPTER", "CHAPER", "Chapter"}
# sunnah.com's untitled placeholder headings (Muslim's number 0, Mishkat's empty one).
PLACEHOLDERS = {"", "باب { ...}"}
INVISIBLE = dict.fromkeys(map(ord, "​‌﻿⁠"), None)


def plain(arabic):
    """The Arabic with harakat and tatweel off and spaces single: what the hand tables key on."""
    text = "".join(c for c in unicodedata.normalize("NFC", arabic or "") if not unicodedata.combining(c))
    return " ".join(text.replace("ـ", "").split())


def tidy(text):
    """Spaces single, invisible characters out, paragraphs kept (al-Bukhari's openings have several)."""
    text = (text or "").translate(INVISIBLE).replace(" ", " ")
    lines = [" ".join(line.split()) for line in text.split("\n")]
    return re.sub(r"\n{3,}", "\n\n", "\n".join(lines)).strip()


def typo_pattern():
    entries = {}
    for wrong, right in TYPOS.items():
        entries[wrong] = right
        if wrong[0].islower():
            entries[wrong[0].upper() + wrong[1:]] = right[0].upper() + right[1:]
    keys = sorted(entries, key=len, reverse=True)
    pattern = re.compile(r"(?<![\w'])(" + "|".join(map(re.escape, keys)) + r")(?![\w])")
    return pattern, entries


TYPO_RE, TYPO_FIX = typo_pattern()


# The honorific as the hadiths themselves write it, "(ﷺ)", for sunnah.com's other spellings: "(pbuh)",
# "the Prophet(pbuh)", "(O Muḥammad pbuh)", "(the prophet's pbuh) mosque", "the Prophet (ﷺ) [SAW]",
# at-Tirmidhi's "His SAW Saying", and "the Prophet (ﷺ) ﷺ" (written twice). Each must still match.
HONORIFICS = [
    (re.compile(r"\s?\(pbuh\)"), " (ﷺ)"),
    (re.compile(r"\bMuḥammad pbuh\)"), "Muḥammad ﷺ)"),
    (re.compile(r"\(the prophet's pbuh\)"), "the Prophet's (ﷺ)"),
    (re.compile(r"\(ﷺ\) \[SAW\]"), "(ﷺ)"),
    (re.compile(r"\bHis SAW\b"), "His (ﷺ)"),
    (re.compile(r"\(ﷺ\) ﷺ"), "(ﷺ)"),
]


def english_fixed(text, used):
    def swap(found):
        used[found.group(1)] += 1
        return TYPO_FIX[found.group(1)]
    text = TYPO_RE.sub(swap, text)
    for index, (pattern, replacement) in enumerate(HONORIFICS):
        text, count = pattern.subn(replacement, text)
        used[("honorific", index)] += 0 if count == 0 else 1
    return text


def load_book(slug, used):
    """The book's headings in the engine's order, cleaned and fixed: dicts with the six texts, `book`
    (sunnah.com's kitab) and `rows` (idInBook)."""
    babs = json.loads((ENGINE / "db/babs" / f"{slug}.json").read_text(encoding="utf-8"))["babs"]
    out = []
    for bab in babs:
        arabic = tidy(bab.get("arabic"))
        english = tidy(bab.get("english"))
        key = plain(arabic)
        # "- باب سنة المغرب بعدها وقبلها:": a list dash and a colon round the title.
        if key.startswith("- ") or key.endswith(":"):
            arabic = re.sub(r":\s*$", "", re.sub(r"^\s*-\s*", "", arabic))
            key = plain(arabic)
        if key in PLACEHOLDERS and not english:
            used["placeholder dropped"] += 1
            continue
        # "باب ) )": the word alone with stray brackets.
        if re.sub(r"[\s()]+", "", key) == "باب":
            arabic = re.sub(r"[\s()]+", "", arabic)
            key = "باب"
            if english in BARE_ENGLISH:
                english = "Chapter"
                used["bare heading"] += 1
        if (slug, english) in CUT:
            used[("cut", slug, english)] += 1
            english = CUT[(slug, english)]
        if not english:
            fix = TRANSLATED.get((slug, key))
            if fix is None:
                raise SystemExit(f"{slug}: a heading with no English and no translation here: {key!r}")
            used[("translated", slug, key)] += 1
            english = fix
        heading = {"book": str(bab.get("book") or ""), "arabic": arabic, "english": english_fixed(english, used),
                   "introArabic": tidy(bab.get("introArabic")), "introEnglish": english_fixed(tidy(bab.get("introEnglish")), used),
                   "endingArabic": tidy(bab.get("endingArabic")), "endingEnglish": english_fixed(tidy(bab.get("endingEnglish")), used),
                   "rows": list(bab.get("hadiths") or [])}
        out.append(heading)
    return out


def apply_moves(slug, headings, shelf, used):
    by_citation = {row.citation: row.idInBook for row in shelf.rows}
    for (book, citation), words in MOVES.items():
        if book != slug:
            continue
        id_in_book = by_citation[citation]
        source = [h for h in headings if id_in_book in h["rows"]]
        assert len(source) == 1, (slug, citation, len(source))
        target = [h for h in headings if words in plain(h["arabic"]) and h["book"] == source[0]["book"]]
        assert len(target) == 1, (slug, citation, words, len(target))
        source[0]["rows"].remove(id_in_book)
        target[0]["rows"].append(id_in_book)
        used[("move", slug, citation)] += 1


def place(slug, headings, shelf):
    """(member, anchors, footers): the heading each row belongs to (None for none), the headings standing
    above each anchor row ({row: [heading index]}), and the closing notes ([(row, heading index)])."""
    order = {row.idInBook: index for index, row in enumerate(shelf.rows)}
    for h in headings:
        h["rows"] = sorted({i for i in h["rows"] if i in order}, key=order.get)
        h["first"] = order[h["rows"][0]] if h["rows"] else None
    anchors, pending, trailing = {}, [], []
    for index, h in enumerate(headings):
        if h["first"] is None:
            # A heading with no hadith goes with the next heading of its kitab.
            pending.append(index)
            continue
        stray = [p for p in pending if headings[p]["book"] != h["book"]]
        trailing += stray
        group = [p for p in pending if headings[p]["book"] == h["book"]] + [index]
        assert h["first"] not in anchors, (slug, h["english"][:60])
        anchors[h["first"]] = group
        pending = []
    trailing += pending
    member, current, last_chapter = [None] * len(shelf.rows), None, None
    for index, row in enumerate(shelf.rows):
        if row.chapterId != last_chapter:
            current, last_chapter = None, row.chapterId
        if index in anchors:
            current = anchors[index][-1]
        member[index] = current
    # A closing note after the last row of its heading (kind 0); a heading with no hadith that closes its
    # kitab after the kitab's last row (kind 1: al-Bukhari's "The eating (of dead animals etc.) out of
    # necessity", the last of his Book of Slaughtering).
    footers = []
    for index, h in enumerate(headings):
        if h["endingArabic"] or h["endingEnglish"]:
            rows = [r for r, m in enumerate(member) if m == index]
            if rows:
                footers.append((rows[-1], index, 0))
    for index in trailing:
        rows = [r for r, m in enumerate(member) if m is not None and headings[m]["book"] == headings[index]["book"]]
        assert rows, (slug, headings[index]["english"][:60])
        footers.append((rows[-1], index, 1))
    return member, dict(sorted(anchors.items())), sorted(footers)


def text_block(h):
    blob = bytearray()
    for field in ("arabic", "english", "introArabic", "introEnglish", "endingArabic", "endingEnglish"):
        raw = h[field].encode("utf-8")
        assert len(raw) < 0xFFFF, (h["english"][:60], field)
        blob += struct.pack("<H", len(raw)) + raw
    return bytes(blob)


def pack(books):
    data = bytearray(b"HCH1") + struct.pack("<B", len(books))
    table_size = sum(1 + len(slug.encode()) + 20 for slug in books)
    start = len(data) + table_size
    table, body = bytearray(), bytearray()
    for slug, (headings, member, anchors, footers) in books.items():
        block = bytearray()
        block += struct.pack(f"<{len(member)}H", *[0xFFFF if m is None else m for m in member])
        for row, group in anchors.items():
            assert group == list(range(group[0], group[0] + len(group))), (slug, row, group)
            block += struct.pack("<IHH", row, group[0], len(group))
        for row, index, kind in footers:
            block += struct.pack("<IHH", row, index, kind)
        texts, offsets = bytearray(), []
        for h in headings:
            offsets.append(len(texts))
            texts += text_block(h)
        offsets.append(len(texts))
        block += struct.pack(f"<{len(offsets)}I", *offsets) + texts
        table += struct.pack("<B", len(slug.encode())) + slug.encode()
        table += struct.pack("<IIIII", len(member), len(headings), len(anchors), len(footers), start + len(body))
        body += block
    return bytes(data + table + body)


def read_back(data, books):
    """The file as the app reads it, held to what was packed."""
    assert data[:4] == b"HCH1" and data[4] == len(books)
    at = 5
    for slug, (headings, member, anchors, footers) in books.items():
        n = data[at]
        assert data[at + 1:at + 1 + n].decode() == slug
        at += 1 + n
        rows, count, anchor_count, footer_count, start = struct.unpack_from("<IIIII", data, at)
        at += 20
        assert (rows, count, anchor_count, footer_count) == (len(member), len(headings), len(anchors), len(footers))
        got = struct.unpack_from(f"<{rows}H", data, start)
        assert [None if g == 0xFFFF else g for g in got] == member
        here = start + 2 * rows
        for row, group in anchors.items():
            assert struct.unpack_from("<IHH", data, here) == (row, group[0], len(group))
            here += 8
        for row, index, kind in footers:
            assert struct.unpack_from("<IHH", data, here) == (row, index, kind)
            here += 8
        offsets = struct.unpack_from(f"<{count + 1}I", data, here)
        texts = here + 4 * (count + 1)
        for index, h in enumerate(headings):
            spot = texts + offsets[index]
            for field in ("arabic", "english", "introArabic", "introEnglish", "endingArabic", "endingEnglish"):
                length, = struct.unpack_from("<H", data, spot)
                assert data[spot + 2:spot + 2 + length].decode("utf-8") == h[field], (slug, index, field)
                spot += 2 + length


# Rows the tests read back, by citation: al-Bukhari's first heading and its opening verse; his Book of
# Faith, which opens on a heading with no hadith; a Maryam hadith put back under its heading; a heading
# finished here; one translated here; a row inside a heading; Muslim's first hadith of a kitab that
# stands under no heading.
SAMPLE_ROWS = [("bukhari", "1"), ("bukhari", "8"), ("bukhari", "4730"), ("nasai", "677"), ("tirmidhi", "2134"),
               ("bukhari", "2"), ("muslim", "520a"), ("riyad_assalihin", "1"), ("mishkat_almasabih", "5521")]


def swift_string(text):
    return json.dumps(text, ensure_ascii=False)


def write_samples(books, shelves):
    out = ["// Generated by Scripts/build_hadith_chapter_headings.py. Do not edit: rerun the script.",
           "// A few rows' chapter headings, as HadithChapterHeadings.bin.lzfse must read back.",
           "",
           "enum HadithChapterHeadingSamples {",
           "    /// (book, citation, the row's place in its book, the English of the headings standing above it",
           "    /// joined by \" | \" (\"\" for none), the English of the heading it belongs to (\"\" for none),",
           "    /// whether the first heading above it has opening words)",
           "    static let rows: [(slug: String, citation: String, row: Int, above: String, belongsTo: String, opens: Bool)] = ["]
    for slug, citation in SAMPLE_ROWS:
        headings, member, anchors, _ = books[slug]
        row = next(i for i, r in enumerate(shelves[slug].rows) if r.citation == citation)
        above = [headings[i] for i in anchors.get(row, [])]
        belongs = headings[member[row]]["english"] if member[row] is not None else ""
        opens = bool(above and (above[0]["introArabic"] or above[0]["introEnglish"]))
        out.append(f'        ("{slug}", "{citation}", {row}, {swift_string(" | ".join(h["english"] for h in above))}, '
                   f'{swift_string(belongs)}, {"true" if opens else "false"}),')
    out += ["    ]",
            "",
            "    /// Per book: (rows, headings, rows a heading stands above).",
            "    static let counts: [String: (rows: Int, headings: Int, anchors: Int)] = ["]
    for slug, (headings, member, anchors, _) in books.items():
        out.append(f'        "{slug}": ({len(member)}, {len(headings)}, {len(anchors)}),')
    out += ["    ]", "}", ""]
    SAMPLES.write_text("\n".join(out), encoding="utf-8")


def main():
    used = Counter()
    books, shelves = {}, {}
    for slug in BOOKS:
        shelf = Hadith(slug)
        shelves[slug] = shelf
        headings = load_book(slug, used)
        apply_moves(slug, headings, shelf, used)
        member, anchors, footers = place(slug, headings, shelf)
        books[slug] = (headings, member, anchors, footers)
    # Every hand fix must have been used, and each once (a typo may stand more than once).
    unused = [k for k in MOVES if ("move",) + k not in used]
    unused += [k for k in CUT if ("cut",) + k not in used]
    unused += [k for k in TRANSLATED if ("translated",) + k not in used]
    unused += [k for k in TYPOS if k not in used and (k[0].upper() + k[1:]) not in used]
    unused += [HONORIFICS[i][0].pattern for i in range(len(HONORIFICS)) if not used[("honorific", i)]]
    twice = [k for k, n in used.items() if isinstance(k, tuple) and k[0] != "honorific" and n > 1]
    if unused or twice:
        raise SystemExit(f"hand fixes not used: {unused}\nused more than once: {twice}")
    total = Counter()
    for slug, (headings, member, anchors, footers) in books.items():
        placed = sum(1 for m in member if m is not None)
        opens = sum(1 for h in headings if h["introArabic"] or h["introEnglish"])
        print(f"  {slug:18} {len(headings):5,} headings  {len(anchors):5,} rows with a heading above  "
              f"{placed:6,} of {len(member):6,} rows under one  {opens:5,} with opening words  {len(footers):3} closing notes")
        total["headings"] += len(headings)
    print(f"  {total['headings']:,} headings; fixed by hand: {sum(1 for k in used if k[0] == 'move')} rows moved, "
          f"{sum(1 for k in used if k[0] == 'cut')} English headings finished or corrected, "
          f"{sum(1 for k in used if k[0] == 'translated')} translated, "
          f"{sum(n for k, n in used.items() if isinstance(k, str) and k in TYPO_FIX)} misspellings, "
          f"{used['bare heading']} bare headings named, {used['placeholder dropped']} placeholders dropped")
    if "--stats" in sys.argv:
        return
    data = pack(books)
    read_back(data, books)
    if "--check" in sys.argv:
        if shipped.read_shipped(OUT) != data:
            sys.exit("HadithChapterHeadings.bin is stale: rebuild with python3 Scripts/build_hadith_chapter_headings.py")
        print(f"HadithChapterHeadings.bin is current ({len(data):,} bytes unpacked)")
        return
    shipped.write_shipped(OUT, data)
    write_samples(books, shelves)
    print(f"{OUT.relative_to(ROOT)}: {len(data):,} bytes unpacked, read back and verified; "
          f"{SAMPLES.relative_to(ROOT)} written")


if __name__ == "__main__":
    main()
