#!/usr/bin/env python3
"""The shape of a chapter title: brackets and quotation marks that open and close, no space before a full stop, no letters
the source garbled ("oneâ€™s"), and the slips its typists made in titles. sunnah.com's English carries them all, and so does
the engine's db/babs/. `hadith_english_names.heading` runs this last, when the names have their marks.

    python3 Scripts/hadith_heading_shape.py     # every title that changes, and the phrases below that match none
"""
import re

L = r"[^\W\d_]"
SHAPE = [(re.compile(pattern), new) for pattern, new in (
    # UTF-8 read as Windows-1252: "oneâ€™s wives", "â€˜ʿIrāq".
    (r"â€˜(?=ʿ)", ""), (r"â€˜", "‘"), (r"ʾ?â?€™(?=s\b)", "'"), (r"al-Bathaaʾ€™", "al-Baṭḥāʾ"),
    # The number stood before it: ": What Has Been Related", ", Giving Charity", ".Selling food", '. "... And for those'.
    (r"^[:.,] ?(?=[\"\[A-Z])", ""),
    (r"(?<=Muḥammad) (?=\))", " ﷺ"), (r"(?<=\() +", ""), (r" +(?=\))", ""),
    (r"(?<=\S) +(?=[,;:?!](?:[\s\"“'‘(]|$))", ""), (r"(?<=[^\s.]) +\.(?=[\s\"“”'’]|$)", "."), (r",(?=, )", ""), (r" ([;,])(?=\w)", r"\1 "),
    (r"(?<=\w):(?=[\"“])", ": "), (r"(?<=[\"”])(?=\([V\d])", " "), (r"(?<=\d\) )\((?=\d)|(?<=\))(?=\(V\.)", lambda m: " " if not m[0] else m[0]),
    # A capital I, or a one, read for the l of "al-".
    (rf"(?<=[(\-] )A[I1]-(?=[ʿʾ]?{L})", "Al-"), (rf"\bA[I1]-(?=[ʿʾ]?{L})", "al-"), (r"Ḥajj At\.Tamattuʿ", "Ḥajj at-Tamattuʿ"),
    (r"(?<!\w)\*(?=\w)([^*\n]{2,20})\*(?!\w)", r"\1"), (r"^\*\*(?=\w|ʿ)", ""),                    # *Aslamnā*
    (r"\b(Then|The|About) \1\b", r"\1"), (r"\b(The) the\b", r"\1"),
    # Allah's praise, typed eight ways.
    (r"\bAllah,? (?:Taa'la|Jt|Taʿālā)(?=[: \"])", "Allah Taʿālā"), (r"\bAllah (?:[aʿ]a?z+ah?'? ?wa'?[Jj]al{1,2}'?|Aza wa'?jal|aza'?wajal|azza'?wajal|ʿAza Wajal|ʿazzah wajal|ʿAzzah wa Jall)\b", "Allah ʿAzza wa Jall"),
    (r"\bAllah (?:Jal|jalāʾ) [Jj]alaaluhu\b", "Allah Jalla Jalāluh"), (r"\bAllah Jalla Jalālahu\b", "Allah Jalla Jalāluh"),
    (r"(?<=Muḥammad )(?:pbuh|jR)\b", "ﷺ"),
)]

# Phrase by phrase, each read beside its Arabic. "^" is the start of a title and "$" its end.
SLIPS = [tuple(line.replace("\\n", "\n").split(" => ")) for line in r"""
an rent matter => an urgent matter
(of goods or wealh) => (of goods or wealth)
wordly work => worldly work
The sheep which qas poisoned => The sheep which was poisoned
death thoes => death throes
when the iqhmah is said => when the iqāmah is said
Zakāh On Cannels => Zakāh On Camels
Zahah On Cattle => Zakāh On Cattle
Rasing The Voice => Raising The Voice
Recting Poetry => Reciting Poetry
Rading To The Jimār => Riding To The Jimār
Concession Alowing => Concession Allowing
Washin His Hands => Washing His Hands
Those That Are Behing Him => Those That Are Behind Him
Take This Groups Place => Take This Group's Place
To Stay Behing => To Stay Behind
Secred Months => Sacred Months
Severly Wounded => Severely Wounded
Being Alloted => Being Allotted
Who Commites Ḥadath => Who Commits Ḥadath
Of Beding The Mouths => Of Bending The Mouths
The Scaredness Of Ṣalāt => The Sacredness Of Ṣalāt
The Wages If The Raqt => The Wages Of The Rāqī
"O allah, => "O Allah,
“O allah, => “O Allah,
On On'e Buttock => On One Buttock
Tawossul => Tawassul
Hoe many times => How many times
Khluq for Men => Khalūq for Men
The Head Of The Muhri If he Dies => The Head Of The Muḥrim If He Dies
Which Ws Used => Which Was Used
In The Filed Fr Grain => In The Field For Grain
(Al-Mu'ahad) 1 => (Al-Muʿāhad)
To Get An 'Iqal 1 => To Get An ʿIqāl
1 al-'Iqal: => Al-ʿIqāl:
that it is symbol of => that it is a symbol of
1: A non-Muslim who => A non-Muslim who
Dead Animals) al-Maytah) => Dead Animals (Al-Maytah)
After Two Months'' => After Two Months"
Khālid ibn Mad'an => Khālid ibn Maʿdān
People of Najed => People of Najd
ad-Duhkan (44) => ad-Dukhān (44)
'And If You Judge, Judge With Justice Between Them" => "And If You Judge, Judge With Justice Between Them"
Jahlilliyyah => Jāhiliyyah
isbaghil-wuḍūʾ => isbāgh al-wuḍūʾ
tuwlul-qunūt => ṭūl al-qunūt
Description Ol Sitting => Description Of Sitting
The Height Of The Suirah => The Height Of The Sutrah
that which ts owed => that which is owed
paid by the shahiqilah => paid by the ʿāqilah
Wear Sandals et => Wear Sandals Etc.
(ﷺ) ft Stay => (ﷺ) Stay
Zakāt Ot Jizyah => Zakāt Or Jizyah
with difficulty, they have) a choice either to fast or) to feed => with difficulty, (they have) a choice (either to fast or) to feed
Sublime: And indeed he saw him at a second descent => Sublime: "And indeed he saw him at a second descent
did the prophet (ﷺ) see his lord => did the Prophet (ﷺ) see his Lord
"Samiʿa Allāhu liman Ḥamidah," Rabbanā => "Samiʿa Allāhu liman ḥamidah," "Rabbanā
"Aṣ-Ṣalātu Jāmiʿah (The Prayer Is Being Assembled) => "Aṣ-Ṣalātu Jāmiʿah" (The Prayer Is Being Assembled)
Ila', Keeping away => Īlāʾ, Keeping away
if you help one another against him$ => if you help one another against him"
To Say; "This Is So-And-So,' => To Say: "This Is So-And-So,"
The Two Ash'aris; => The Two Ashʿarīs;
^What Has Been Related Regarding] What => [What Has Been Related Regarding] What
Wuḍūʾ Of he Prophet => Wuḍūʾ Of The Prophet
Wiping Over he Khuff => Wiping Over The Khuff
It Is Disliked Urinate => It Is Disliked To Urinate
Lord Of All That Exits.) => Lord Of All That Exists.)
What Supplications Is Said => What Supplication Is Said
Ṭawāf Mudtabi'an => Ṭawāf Muḍṭabiʿan
Departing From Jam'is before => Departing From Jamʿ before
The Rising Of the Sun => The Rising Of The Sun
Who Has What Wil Fulfill => Who Has What Will Fulfill
Mawadih [Wounds => Mūḍiḥah [Wounds
"The World Is Compared To The Hereafter Is But Like What One Of You Gets When Placing His Water In The Sea => "The World Compared To The Hereafter Is But Like What One Of You Gets When Placing His Finger In The Sea"
says: 'My Wealth, My Wealth"' => says: 'My Wealth, My Wealth'
"Those Who Are Filled Most in the World$ => "Those Who Are Filled Most in the World"
"If You Were to Mix It into the Water of the Sea$ => "If You Were to Mix It into the Water of the Sea"
"Look at Those Who are Below You$ => "Look at Those Who are Below You"
And Establish The Ṣalāh$ => And Establish The Ṣalāh"
“None Of You Should Say, “Forgive Me If You Wish” => “None Of You Should Say, ‘Forgive Me If You Wish’”
"The Muslims Is The One => "The Muslim Is The One
Sūrat al-Muntahanah => Sūrat al-Mumtaḥinah
Regarding al-Muawwadhtayn (Sūrat al-Falāḥ => Regarding al-Muʿawwidhatayn (Sūrat al-Falaq
Al-Karifun, as-Sajdah => Al-Kāfirūn, as-Sajdah
at-Tahmud, And => at-Taḥmīd, And
“O Allah, Inspire Me With Me Guidance” => “O Allah, Inspire Me With My Guidance”
I Seek Refuge In Your From => I Seek Refuge In You From
Umahatul-Awlād => Ummahāt al-Awlād
concerning Isthikhara Prayer => concerning Istikhārah Prayer
Salatul-Isthikharah => Ṣalāt al-Istikhārah
Prohibition Of Muhabadhah => Prohibition Of Munābadhah
al-Ishtinshaq => al-Istinshāq
The Jadh'an => The Jadhaʿah
About al-Tathwīb => About at-Tathwīb
(1):(Ch. 2) => (1): (Ch. 2)
In Women's Shu'ur => In Women's Shuʿur
The Time For Zurh Prayer => The Time For Dhuhr Prayer
"Subḥānak Allahumman => "Subḥānaka Allāhumma
Recite The Faithah => Recite The Fātiḥah
On The Kasirah => On The Khāṣirah
In The State Of Ikhitsar => In The State Of Ikhtiṣār
"Bismilaahir-Rahmanir-Raḥīm" => "Bismillāhir-Raḥmānir-Raḥīm"
"Bismillahir-Rahmanir-Raḥīm => "Bismillāhir-Raḥmānir-Raḥīm
Spoils (Salab To The Person => Spoils (Salab) To The Person
There are Janazaha For => There Are Funerals For
A Mukathib => A Mukātab
Selling A Mudabbir => Selling A Mudabbar
Refutation Of The Murji'ah => Refutation Of The Murjiʾah
Taking Something From The Fāʾi => Taking Something From The Fayʾ
non-mahrmam => non-maḥram
'Lā Ilāha Illahllah' => 'Lā Ilāha Illallāh'
Graves of the Dhālimīn => Graves of the Ẓālimīn
Optional (Tawawih) => Optional (Tarāwīḥ)
Actions to Allah (swt) => Actions to Allah (SWT)
Honouring Parents: The Words of Allah Almighty: "We have instructed$ => Honouring Parents: The Words of Allah Almighty: "We have instructed man to be good to his parents"
he faced him completely,$ => he faced him completely, and when he turned away, he turned away completely
Someone say says, "A person is given an answer => Someone who says, "A person is given an answer as long as he is not hasty"
A man saying, No, by your father" => A man saying, "No, by your father"
When someone asks permission to enter, he says, => When someone asks permission to enter and is told, "Wait until I come out," where does he sit?
"Can I come in?" and does not$ => "Can I come in?" and does not give the greeting
"Who is it?" and is answered,$ => "Who is it?" and is answered, "Me"
he is told, "Enter$ => he is told, "Enter in peace"
Surm (meaning => Ṣarm (meaning
the grape "kurm" => the grape "karm"
The bad omen (tayyara) => The bad omen (ṭiyarah)
It is Makrooh => It is Makrūh
God's messenger stood => God's Messenger stood
tradition of al-Barāʾ, ‘God's => tradition of al-Barāʾ, “God's
“What I give you...has been => “What I give you...” has been
We shall mention, the traditions => We shall mention the traditions
place of setting'' has => place of setting" has
of all creatures,... Abū => of all creatures,..." Abū
ʿAbd Hurayrah and Jābir => Abū Hurayrah and Jābir
"A band will certainly gain... have => "A band will certainly gain..." have
of God over food...has => of God over food..." has
the Book (the Quran)$ => the Book (the Quran)"
of Banū so-and-so? => of Banū so-and-so"?
To observe fasting (according to Islamic teachings)] during => To observe fasting (according to Islamic teachings) during
Iqāmat-aṣ-Ṣalāt [the offering of aṣ-Ṣalāt (the prayers).$ => Iqāmat-aṣ-Ṣalāt [the offering of aṣ-Ṣalāt (the prayers)].
He said, "No, [I will go on shortening the$ => He said, "No, [I will go on shortening the Ṣalāt] until we enter it."
What is disliked of praising a person] => What is disliked of praising a person
(Jerusalem).$ => (Jerusalem)).
from the roots of the Arāk tree$ => from the roots of the Arāk tree)
A Junub person) can go out => A Junub (person) can go out
Statement of Allah " And take => Statement of Allah: "And take
building the Kaʿbah as a place of prayer => building the Kaʿbah) as a place of prayer
facing a Rāḥilah camel, a tree or a camel saddle as a Sutra). => facing a Rāḥilah (camel), a tree or a camel saddle as a Sutrah.
after the compulsory (congregational) Ṣalāt (prayers$ => after the compulsory (congregational) Ṣalāt (prayers)
generosity or with injury…” (V.2:262$ => generosity or with injury…” (V.2:262)
(What is said regarding the invitation => What is said regarding the invitation
answered you (saying: => answered you (saying):
[when you pray)] => [when you pray]
"Say (O Muḥammad ﷺ: 'O mankind. => "Say (O Muḥammad ﷺ): 'O mankind.
(Muḥammad ﷺ and Abū Bakr were => (Muḥammad ﷺ and Abū Bakr) were
'Whether you (O Muḥammad ﷺ ask => "Whether you (O Muḥammad ﷺ) ask
My Message to My worshippers)]." => My Message to My worshippers).
Referring to the Statement of Allah تعالى): => Referring to the Statement of Allah تعالى:
partners should he set up => partners should be set up
but He forgives expect that => but He forgives except that
near of kin.'… => near of kin."…
aṣ-Ṣalātu fir-Riḥāl [Offer => "Aṣ-Ṣalātu fir-Riḥāl [Offer
saying: Aṣ-Ṣalātu => saying: "Aṣ-Ṣalātu
"Allah frightens His slaves with Kusūf (eclipse)$ => "Allah frightens His slaves with Kusūf (eclipse)"
Kurayb: “Umm Salamah said as above => Kurayb: Umm Salamah said as above
and abstain from begging" => and abstain from begging
"Look after my date-palm trees...$ => "Look after my date-palm trees..."
I would have been one of the Anṣār$ => I would have been one of the Anṣār”
the state of the Anṣār and the Muhājirūn$ => the state of the Anṣār and the Muhājirūn”
“(And remember) when you ran away$ => “(And remember) when you ran away…”
Glory is to Him.. (V.2:116) => Glory is to Him..." (V.2:116)
that you, may become al-Muttaqun (V.2:183). => that you may become al-Muttaqūn.” (V.2:183)
must observe Ṣawm (fast) that month... (V.2:185) => must observe Ṣawm (fast) that month..." (V.2:185)
forbidden Ribā (usury) (V.2:275) => forbidden Ribā (usury)..." (V.2:275)
'Allah has not instituted things => "Allah has not instituted things
Statement of Allah: 'And never (O => Statement of Allah: "And never (O
the Muhājirūn and the Anṣār...' (V.9:117) => the Muhājirūn and the Anṣār..." (V.9:117)
^And (He did forgive also) the three => "And (He did forgive also) the three
(Iqāmat aṣ-Ṣalāt)" at the two ends => (Iqāmat aṣ-Ṣalāt) at the two ends
"He (Solomon peace be upon him) said: "My Lord! => "He (Solomon peace be upon him) said: 'My Lord!
You are the Bestower." (V.38:35) => You are the Bestower.'" (V.38:35)
cry: "O Mālik (Keeper of Hell)! Let your Lord make an end of us' => cry: 'O Mālik (Keeper of Hell)! Let your Lord make an end of us.'
son of Mary said: "O Children => son of Mary said: 'O Children
wives better than you... (V.66:5) => wives better than you..." (V.66:5)
And can one say: “I forgot such and such a Verse? => And can one say: “I forgot such and such a Verse”?
'And those among you who have not come => "And those among you who have not come
allowed to you...?$ => allowed to you...?"
^Eat of the lawful things that => "Eat of the lawful things that
For the benefit of yourselves$ => For the benefit of yourselves..."
'Verily! Allah enjoins al-ʿAdl => "Verily! Allah enjoins al-ʿAdl
is only the heart of a believer$ => is only the heart of a believer"
‘Can’t be that => “Can’t be that
‘And whoever of you => “And whoever of you
Enter not the Prophet (ﷺ) ’s (ﷺ) houses => “Enter not the Prophet’s (ﷺ) houses
Jawāmiʿ Kalim’ => Jawāmiʿ al-Kalim”
brought up under My Eye.$ => brought up under My Eye.”
him whom He permits….’ => him whom He permits….”
said, “Whoever does not recite al-Fātiḥah of the Book in his Ṣalāt, his Ṣalāt is invalid$ => said, “Whoever does not recite al-Fātiḥah of the Book in his Ṣalāt, his Ṣalāt is invalid”
understand and remember….’ => understand and remember….”
in al-Lawḥ al-Maḥfūẓ.$ => in al-Lawḥ al-Maḥfūẓ.”
does not perform ablution;$ => does not perform ablution
(mosques) over the graves,$ => (mosques) over the graves
Shadows Of The Swords;$ => Shadows Of The Swords'
about al-Kalal,a (those => about al-Kalālah (those
(i.ei., ruler) => (i.e., ruler)
their belief with Zuim (wrong => their belief with Ẓulm (wrong
Satan'a tying => Satan's tying
Mu'takif not to => A Muʿtakif is not to
delivering the Khutna (religious => delivering the Khuṭbah (religious
The mark of the Musall => The mark of the Muṣallā
the Muṣṣallā => the Muṣallā
Tashah-dud (At-Tahiyyat) => the Tashahhud (at-Taḥiyyāt)
Tahayyat-al-Masjid => Taḥiyyat al-Masjid
Tahayyat-ul-Masjid => Taḥiyyat al-Masjid
Tahayyat-ul Masjid => Taḥiyyat al-Masjid
Lā ilāha ilallāh => Lā ilāha illallāh
for Sa'ad ibn => for Saʿd ibn
ʿUmar Radiyallahu ʿAnhu => ʿUmar رضي الله عنهما
Here Saqada is => Here Ṣadaqah is
managing the Waaf => managing the Waqf
The Auqāf, Kharāj => The Awqāf, Kharāj
employee for Mushrikum => employee for a Mushrik
a Dhimmiin share-cropping => a Dhimmī in share-cropping
an innocent Dhimi => an innocent Dhimmī
neighbourness of mine => neighbouress of mine
al-Mushirkat => al-Mushrikāt
al-Bunduqa$ => al-Bunduqah
al-Maṣbūra, and Mujaththamah => al-Maṣbūrah, and al-Mujaththamah
The Jaib (pocket) => The Jayb (pocket)
Al-Ihitiba' => Al-Iḥtibāʾ
Qassiiy => Qassī
Al-Birr and as-Sila => Al-Birr and aṣ-Ṣilah
"Marahaba" => "Marḥaba"
The neame: => The name:
Tashmu to the sneezer => Tashmīt to the sneezer
"La 'amrullah" => "La-ʿamru-llāh"
At-Ta’rid => At-Taʿrīḍ
of al-Ash’ariyun and => of al-Ashʿariyyūn and
Taiy’ => Ṭayyiʾ
(Khosrau) and Qayṣer => (Khosrau) and Qayṣar
An_namīmah => An-Namīmah
Al-Isthihada [bleeding => Al-Istiḥāḍah [bleeding
Al-Khaukhah => Al-Khawkhah
al-Miswar ibn Makhzama => al-Miswar ibn Makhramah
for Allah's safe on my mother's => for Allah's sake on my mother's
Number of lashes in the case of taʿzeer => Number of lashes in the case of taʿzīr
keys of the Ghaib, (all that is hidden), none => keys of the Ghayb (all that is hidden), none
Musrifun => Musrifūn
Hittatun => Ḥiṭṭatun
completely the Aurah => completely the ʿAwrah
Zalimun => Ẓālimūn
Zalimün => Ẓālimūn
Ẓalimūn => Ẓālimūn
al-Lāt and al-'Uza => al-Lāt and al-ʿUzzā
al-Mufsidun => al-Mufsidūn
Muhsinun => Muḥsinūn
al-Muttaqun => al-Muttaqūn
of the Mujahidun => of the Mujāhidūn
al-Mulhidun => al-Mulḥidūn
Dhul-Hajjah => Dhul-Ḥijjah
over his Rahila (mount) => over his Rāḥilah (mount)
by Wasiya => by Waṣiyyah
Hanut (a => Ḥanūṭ (a
To apply Hanut => To apply Ḥanūṭ
to say Takbirat => to say Takbīrāt
number of Tasbihs => number of Tasbīḥs
becomes Najas => becomes Najis
is Najasun (impure) => is Najas (impure)
marry the Salihun => marry the Ṣāliḥūn
(remember) Lout (Lot) => (remember) Lūṭ (Lot)
the family of Lout => the family of Lūṭ
az-az-Zalimün => aẓ-Ẓālimūn
az-Ẓālimūn => aẓ-Ẓālimūn
Those Angles => Those Angels
sixteen Farsakh (distance => sixteen Farsakhs (distance
Sūrat Ale-ʿImrān => Sūrat Āl ʿImrān
Sūrat al-ʿImrān => Sūrat Āl ʿImrān
Sūrat Ta Ha => Sūrat Ṭā Hā
Sūrat Fatir => Sūrat Fāṭir
Sūrat Ghafir => Sūrat Ghāfir
Sūrat Fussilat => Sūrat Fuṣṣilat
Sūrat Noon => Sūrat Nūn
Sūrah al-Fathiha => Sūrah al-Fātiḥah
Sūrat al-Fil => Sūrat al-Fīl
Sūrat al-Hadeed => Sūrat al-Ḥadīd
Sūrat al-Infitar => Sūrat al-Infiṭār
Sūrat al-Inshiqaq => Sūrat al-Inshiqāq
Sūrat al-Ma'arij => Sūrat al-Maʿārij
Sūrat al-Ma’arij => Sūrat al-Maʿārij
Sūrat al-Muddathir => Sūrat al-Muddaththir
Sūrat al-Mutaffifeen => Sūrat al-Muṭaffifīn
Sūrat al-Waaqiʿah => Sūrat al-Wāqiʿah
Sūrat al-ʿAadiyat => Sūrat al-ʿĀdiyāt
Sūrat an-Naba’ => Sūrat an-Nabaʾ
Sūrat ar-Rum => Sūrat ar-Rūm
Sūrat ash-Shura => Sūrat ash-Shūrā
Sūrat ash-shams => Sūrat ash-Shams
Sūrat at-Takweer => Sūrat at-Takwīr
Sūrat at-Takwir => Sūrat at-Takwīr
Sūrat at-Teen => Sūrat at-Tīn
Sūrat al-Quraysh => Sūrat Quraysh
Yā Seen (Yā-Seen) => Yā Sīn (Yā-Sīn)
"Idhas-samaa'unshaqqat" => "Idhas-samāʾu-nshaqqat"
Idhat-Sama'un-Shaqqat => Idhas-Samāʾu-nshaqqat
"Lem yakun" => "Lam yakun"
"Tabbat yadaa" => "Tabbat yadā"
Allah's (SWT) Saying "But If he is poor => Allah's (SWT) Saying: "But if he is poor
Salatul-Ḥājah => Ṣalāt al-Ḥājah
indignant that God" => indignant than God"
'... and believes in al-Ḥusnā." => "... and believes in al-Ḥusnā."
(according to what benefits Islam)...$ => (according to what benefits Islam)..."
Forelocks Of Horses Until The Day of Judgment$ => Forelocks Of Horses Until The Day of Judgment"
(Muḥammad ﷺ,), the Prophet => (Muḥammad ﷺ), the Prophet
[(this Quran), the Taurat (Torah) => [(this Quran), the Tawrāt (Torah)
and also Allah's Word: "Be! - and he was, i.e., ʿĪsā (Jesus) son of Maryam (Mary); and follow => and also Allah's Word: 'Be!' - and he was, i.e., ʿĪsā (Jesus) son of Maryam (Mary)]; and follow
the Verse (Statement of Allah تعالى "So by => the Verse (Statement of Allah تعالى): "So by
to be worshipped but Allah.) => to be worshipped but Allah).
تعالى: The bedouins say, 'We believe,' Say => تعالى: "The bedouins say, 'We believe.' Say
Allah جل جلاله said: “And you find no water, then perform Tayammum.” (V.4:43). => Allah جل جلاله said: ‘And you find no water, then perform Tayammum.’” (V.4:43).
Ṭawāf of) the Kaʿbah (V.7:31). => Ṭawāf of) the Kaʿbah.” (V.7:31).
(i.e., at the time of Asr prayer).$ => (i.e., at the time of Asr prayer)."
torment for the disbelievers. (V.4:101-102) => torment for the disbelievers." (V.4:101-102)
in His Warning (Hell)] (V.2:45). => in His Warning (Hell)]” (V.2:45).
al-Khashi‘un, [i.e. => al-Khāshiʿūn [i.e.
lead them in compulsory Ṣalāt (prayer). If a person has => lead them in compulsory Ṣalāt (prayer).” If a person has
the path of hardship.' (92:5-10) => the path of hardship." (92:5-10)
[8 types of people. Al-Ḥasan => [8 types of people]. Al-Ḥasan
Khumus is compulsory on it. Some people => Khumus is compulsory on it.” Some people
first ten days of Dhul-Ḥijjah. And Ibn => first ten days of Dhul-Ḥijjah.” And Ibn
pilgrimage Ḥajj and ʿUmrah)]. => pilgrimage (Ḥajj and ʿUmrah)].
when Abraham prayed, "My Lord! => when Abraham prayed, 'My Lord!
incline towards them ..." (14:35-37) => incline towards them ...'" (14:35-37)
over his Rāḥilah (mount).$ => over his Rāḥilah (mount).”
over his Rāḥilah (mount).\n => over his Rāḥilah (mount).”\n
and stab the right side => and stabbed the right side
towards the Qiblah (Kaʿbah at Makkah).$ => towards the Qiblah (Kaʿbah at Makkah).”
prostration (in prayer).' “And proclaim => prostration (in prayer).' And proclaim
better for him with his Lord.” (V.22:26-30) => better for him with his Lord." (V.22:26-30)
other kinds of offerings (as Hady). And => other kinds of offerings (as Hady).” And
decline of the sun (after Dhuhr).$ => decline of the sun (after Dhuhr)."
(in its superiority); Muḥammad said, => (in its superiority).” Muḥammad said,
the pots or other meals. Al-Ḥasan => the pots or other meals.” Al-Ḥasan
said, "The Prophet (ﷺ) said, "It (i.e. Siwāk) => said, "The Prophet (ﷺ) said, 'It (i.e. Siwāk)
seeking Allah's pleasures." ʿAṭāʾ => seeking Allah's pleasures.'" ʿAṭāʾ
and she did not object. Al-Ḥasan => and she did not object.” Al-Ḥasan
wheat in ears for pure wheat).$ => wheat in ears for pure wheat)."
one-third of his property. And Allah => one-third of his property.” And Allah
in taking account. "There is a share => in taking account. There is a share
(up to) Able to do all things." => (up to) "... Able to do all things."
sign of granting security.)$ => sign of granting security.)"
month (of Ramaḍān i.e. is present at his home), he must observe Sawm (fasts) that month"... => month (of Ramaḍān, i.e. is present at his home), he must observe Ṣawm (fasts) that month..."
""".strip().splitlines() if " => " in line]


def shaped(text):
    if text.count("“") != text.count("”") and '"' in text:                     # "one kind opens it, the other closes”
        text = text.replace("“", '"').replace("”", '"')
    for pattern, new in SHAPE:
        text = pattern.sub(new, text)
    for old, new in SLIPS:
        if old[0] == "^":
            text = new + text[len(old) - 1:] if text.startswith(old[1:]) else text
        elif old[-1] == "$":
            text = text[:1 - len(old)] + new if text.endswith(old[:-1]) else text
        else:
            text = text.replace(old, new)
    return text


def main():
    import json
    from pathlib import Path
    import build_hadith_chapter_headings as books
    import hadith_english_names as names
    seen, changed = "", 0
    for slug in books.BOOKS:
        for bab in json.loads((books.ENGINE / "db/babs" / f"{slug}.json").read_text(encoding="utf-8"))["babs"]:
            fields = [bab.get(field) or "" for field in books.TEXTS]
            for before, after in zip(names.heading(fields, shape=False)[1::2], names.heading(fields)[1::2]):
                seen += after + "\n"
                if before != after:
                    changed += 1
                    print(f"{slug} {bab.get('book')}.{bab.get('number')}: {before[:110]!r}\n    {after[:110]!r}")
    for old, new in SLIPS:
        if new not in seen:
            print("matches no title:", old)
    print(changed, "texts change")


if __name__ == "__main__":
    main()
