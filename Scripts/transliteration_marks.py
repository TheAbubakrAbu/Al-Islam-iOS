#!/usr/bin/env python3
"""The app's one English spelling of Arabic: marked letters everywhere (Abu, 2026-12-22: "use diacritics in
English transliteration everywhere"). Library of Congress letters: ḥ ṣ ḍ ṭ ẓ ʿ ʾ ā ī ū, with th j kh dh sh gh q
as they are, and the article written as it is said (ar-Raḥmān, wa-l-ḥamdu). Seven words stay plain English in a
sentence: Allah, Islam, Muslim, Quran, hadith, Makkah and Madinah, with their English forms. So do the prayers'
own names: Fajr, Shurooq, Dhuhr, Asr, Maghrib, Isha, Jumuah and Duha. Names people and
products own stay theirs (Saheeh International, The Clear Quran, Mustafa Khattab). The full rules, and why, are
in Docs/Product/Transliteration Design.md.

What each part of the app takes its marks from:

  * the ayahs and the word cards: Scripts/quran_transliteration.py, letter by letter from the Hafs text
  * recited lines (duas, dhikr, the grammar course's examples): `lines` in transliteration_marks.json, each made
    from its own Arabic and read by hand where the two differed
  * everything else: this file, from the word list in the same JSON

How the interface shows it: a string that is a key of Resources/Localizable.xcstrings keeps its plain key, in
the source and in all fourteen translations, and gets a marked English value. Saved settings, searches and code
that compares such a word go on working, and only what English readers see changes. Text that is not in the
catalog (the Islam tab's articles) is written with its marks in the source itself.

    python3 Scripts/transliteration_marks.py --check      # what is still written the old way; changes nothing
    python3 Scripts/transliteration_marks.py --check-text # the same without the data packs: a few seconds
    python3 Scripts/transliteration_marks.py --catalog    # marks the catalog's English
    python3 Scripts/transliteration_marks.py --catalog <the build's Intermediates.noindex folder>   # and the texts
                                                          # that build looks up but the catalog does not have yet
    python3 Scripts/transliteration_marks.py --source     # marks the articles in the Swift files
    python3 Scripts/transliteration_marks.py --packs      # marks the data packs that hold prose
    python3 Scripts/transliteration_marks.py --guesses    # the catalog's words no list knows, spelled from their
                                                          # letters alone: read them after new text, --check cannot

Every pass can be run again: text that has its marks is left alone. `mark(text)` is the function to import.
"""
import collections
import functools
import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "Scripts"))
import transliteration as T  # noqa: E402  the older style: its Swift reader and its English dictionary

DATA = json.loads((ROOT / "Scripts/transliteration_marks.json").read_text())

PL=str.maketrans({'ā':'a','ī':'i','ū':'u','ē':'e','ḥ':'h','ṣ':'s','ḍ':'d','ṭ':'t','ẓ':'z','Ā':'a','Ī':'i','Ū':'u','Ḥ':'h','Ṣ':'s','Ḍ':'d','Ṭ':'t','Ẓ':'z','â':'a','î':'i','û':'u','ı':'i'})
QUOTES="‘’'`ʿʾʼ"
def skey(w):
    w=w.lower().translate(PL)
    w=re.sub(f"[{QUOTES}]",'',w)
    w=re.sub('a{2,}','a',w); w=re.sub('e{2,}|i{2,}','i',w); w=re.sub('o{2,}|u{2,}','u',w)
    return w
def keys(m):
    k=skey(m); out=[k]
    if 'ẓ' in m or 'Ẓ' in m: out.append(skey(m.replace('ẓ','dh').replace('Ẓ','dh')))
    return out
LEX=DATA["words"]; ALIAS=DATA["alias"]; OLDNULL=set(DATA["plain"]); LINES=DATA["lines"]; SETTLED=set(LINES.values())|{'%@ Ha','%lld Ch • %@ Ha','Noon'}  # "Noon" alone is midday (Dhuhr's meaning); the letter has a key of its own
AL={'ā':'(?:aa|a|A|Aa|AA|ā|Ā)','ī':'(?:ee|ii|i|I|Ee|EE|ī|y|iy)','ū':'(?:oo|uu|u|U|Oo|OO|ū|w|ou)','ḥ':'[hHḥḤ]','ṣ':'[sSṣṢ]','ḍ':'[dDḍḌ]','ṭ':'[tTṭṬ]','ẓ':'(?:[zZẓẒ]|[dD][hH])',
    'ʿ':"[‘'`ʿʼ’]?",'ʾ':"[’'`ʾʼ‘]?"}
@functools.lru_cache(None)
def pattern(m):
    out=[]
    for i,ch in enumerate(m):
        if ch in AL: out.append(AL[ch])
        elif ch in 'hsdtz': out.append(f'[{ch}{ch.upper()}]' if i==0 else ch)
        elif ch.isalpha(): out.append(f'[{ch}{ch.upper()}]' if i==0 or True else ch)
        else: out.append(re.escape(ch))
    return re.compile(''.join(out)+f"[{QUOTES}]?$")
def compatible(surface,m):
    s=surface if not (len(surface)>2 and surface.isupper()) else surface.lower()
    return pattern(m).match(s) is not None

# ------------------------------------------------------------------ words
PLAIN=set('''allah islam islamic islamically muslim muslims quran quranic qurans quranist quranists hadith hadiths makkah madinah makkan madinan
mecca medina meccan medinan islamqa allahs abbasid abbasids umayyad umayyads fatimid fatimids sufism shiism kufan kufans basran basrans iraqi yemeni
uthmanic khattab elmallah'''.split())
ENG=set(w.strip().lower() for w in open('/usr/share/dict/words'))-{'taa','sura','dada'}
ALWAYS=set('''ghafir hanif hanifs tufan abdal ahmadi ahmadis maghribi utum samarra fatiha ayah ayahs fatwa fatwas ihram imam imams imamah jihad khatib khutbah khutbahs kitab majlis masjid mahdi mihrab mufti muharram salat salaam sahib sufi sufis sunni sunnis
surah surahs sura suras soorah wali walis wudu shawwal hanafi hanafis alif iddat jumada hammam maghrib shaban ramadan zakat dhu mudd bismillah tasbih tafsir jinn jinns waqf umma sunna alifs
kalima kalam sharia kaaba hijra hajj minbar shahada shahadah tariqa wadi wadis murshid qadi qadis talib riba kafir kafirs iman hijab umrah'''.split())
CAPS=set('''mirza ghulam akka abbas abu alawi ali amir amin amma anas ansar asha ashir ata awn bara bari birr hadi hakeem hakim harb hasan hud hubb ibad ilyas jami jarrah lut loot malik maliki malikis
mani mina moosa mulk musa nadir nasi rabi rahim rum saba safar safi salam salm samiri sara sarah sham taha thamud tin tur ud ula wadd walid zad arid haram hisn
waasi samad kahf nahl naml nur nas masad jamal qadr fath noor saad abd amr zayd abdul adil adnan asad azim badr bilal dar dawud faruq fadl fihr hafiz halim halimah hamid hanif harith hisham idris jabir jafar kamal
khadir khalid khalil khidr kisra latif mahmud majid mansur mansoor marwan mikail mubarak mudar munir mustafa nasir qasim rashid sabir salih salim salman shahid sharif sulayman talha tariq umar uthman yasin yazid yusuf zahir ziyad zubayr sab
isa layla mannan mughni muqit muhyi sadr salam shakur wahid wakil wakeel wasi zahra hafsa hamza salah said_ jumada lam'''.split())
ARTICLE=re.compile(r"(?:^|(?<=[\s(“\"'‘’\-—]))(?:[AaWwBbLlFf]*[AaIiUu]?)(?:l|r|n|s|z|d|t|S|D|T|sh|dh|th|Dh|DH|R|N|Z|L)-$")
def case(src,dst):
    letters=[c for c in src if c.isalpha() and c not in 'ʿʾ']
    if len(letters)>1 and all(c.isupper() for c in letters): return dst.upper()
    if letters and letters[0].isupper():
        for i,ch in enumerate(dst):
            if ch.isalpha() and ch not in 'ʿʾ': return dst[:i]+ch.upper()+dst[i+1:]
    return dst
INFO=re.compile(r'aa|ee|oo|ii|uu|[a-z‘’](?:[HSTZ](?![A-Y])|D(?!h[A-Z]))')
HEAVY={'H':'ḥ','S':'ṣ','T':'ṭ','D':'ḍ','Z':'ẓ'}
NOTARABIC=set('''noaa sheettrace preemption preeminence preeminent preexisting reelection reenter reentry bluetooth google freesound moonsight moonsighting changan oromoo soomaali beep beeps bloodwit cooldown feebleminded goodbye goodbyes smoothstep splooge toolbar toolbars meeus speeli unbookmark noreen maach daaoub norin noorin mazrooei mazroyi mehmood shreem appendix keen aurebesh hadaaiqa'''.split())
# an English word no list holds, told by how it ends ("Facebook"); never an ending Arabic has (Dawood, maqtool)
ENGLISH_END=re.compile(r'(?:book|screen|week|sheet|street|school|proof|wheel|sleep|speed)(?:s|er|ers|ing)?$')
APPWORD=set('''islam ayah ayahs surah surahs quran hadith hadiths tajweed qiraah prayer adhan hijri arabic reciter similar linguistic activity linesh kfgqpc bookmark unbookmark tajweedh word verse theme skytrack'''.split())
def glued(w):
    if lookup(w): return False
    parts=re.findall('[A-Z]?[^A-Z]+',w)
    if len(parts)<2: return False
    a,b=parts[0].lower(),parts[1].lower()
    en=lambda x:x in ENG or T.english(x) or x in APPWORD
    return (len(a)>=3 and en(a) and (len(b)>=3 and en(b) or b[:2]=='ex')) or a in APPWORD or w[0].islower() and any(w.startswith(x) for x in ('active','advanced','all','application')) and en(b)
def mechanical(w):
    """A word whose own letters say how it is written: SaHeeH, kitaabun, ya‘lamoona."""
    if w.isupper() or glued(w) or w.lower() in NOTARABIC or re.search('([aeiou])\\1\\1',w.lower()): return None
    s=w
    lead=s[0]; body=s[1:]
    body=re.sub('Dh',lambda m:'ẓ',body)
    body=''.join(HEAVY.get(c,c) for c in body)
    s=lead+body
    s=re.sub('aa','ā',s); s=re.sub('Aa','Ā',s); s=re.sub('ee|ii','ī',s); s=re.sub('Ee','Ī',s); s=re.sub('oo|uu','ū',s); s=re.sub('Oo','Ū',s)
    s=s.replace('‘','ʿ').replace('’','ʾ')
    return s
def lookup(w):
    """The marked spelling of a word (lower case), or None."""
    k=skey(w)
    for a in (w.lower().translate(PL).strip(QUOTES), re.sub(f'[{QUOTES}]','',w.lower().translate(PL)), k):
        if a in ALIAS: return ALIAS[a]
    c=LEX.get(k)
    if c:
        ok=[m for m in c if compatible(w,m)]
        if not ok: return None
        # two words with the same letters (‘arD breadth, arD earth): the marks the writer did type decide
        open_=w[:1] in QUOTES
        return min(ok,key=lambda m:(m[0]=='ʿ')!=open_) if len(ok)>1 else ok[0]
    for a,b in (('ai','ay'),('au','aw'),('ei','ay'),('dh','z')):
        if a in k:
            c=LEX.get(k.replace(a,b))
            if c and b!='z': return c[0]
    if len(k)>4 and k.endswith('a') and k+'h' in LEX: return next((m for m in LEX[k+'h'] if compatible(w+'h',m)),None)
    return None

# ------------------------------------------------------------------ text
WORD=re.compile(r"[A-Za-zÀ-ɏḀ-ỿʿʾ‘’'`]*[A-Za-zÀ-ɏḀ-ỿ][A-Za-zÀ-ɏḀ-ỿʿʾ‘’'`]*")
ART=re.compile(r"^((?:[Ww]a|[Bb]i|[Ff]i|[Ll]i|[Mm]ina|[‘'ʿ]?[Aa]la|[‘'ʿ]?[Aa]ni|[Ii]la|[Dd]hu|[Aa]bu|[Ww]|[Bb]|[Ff]|[Kk]a)?[AaIiUu]?)(l|sh|dh|Dh|th|r|n|s|z|d|t|S|D|T|R|N|Z|L|SH|DH|TH)$")
SUNL=('sh','dh','th','t','d','r','z','s','ṣ','ḍ','ṭ','ẓ','n','l')
COMMAND=re.compile(r'(?i)(?:takun|tan[zẓ]ur|taʾti|tafra[hḥ]ū?|tukmil[uū]|na[hḥ]mil|ta[hḥ]tasib|ta[sṣ]bir)\b')
def sun(m):
    m=m.lstrip('ʿʾ').lower() if m[:1] not in 'ʿʾ' else ''
    for s in SUNL:
        if m.startswith(s): return s
    return None
MK='āīūḥṣḍṭẓʿʾĀĪŪḤṢḌṬẒ'
AW=r"(?:[A-Za-z]{0,3}[-])?[A-Za-z%s]*[%s][A-Za-z%s]*"%(MK,MK,MK)
ARTW=r"(?:[Aa](?:l|sh|dh|th|[rnszdtṣḍṭẓ])-)"
S2=r"(?:sh|dh|th|[rnszdtṣḍṭẓ])"
def _part(m):
    p=m.group(1); return p+'-'
def particles(t):
    t=re.sub(rf"(?<![\w‘’'\-%s])([Ww]a) (?={ARTW})"%MK,lambda m:m.group(1)+'-',t)
    t=re.sub(rf"(?<![\w‘’'\-%s])([Ww]a-)[Aa](?=(?:l|{S2})-)"%MK,lambda m:m.group(1),t)
    t=re.sub(rf"(?<![\w‘’'\-%s])([Ww]a) (?={AW}|\ue000|(?:la|lam|lan|man|min|in|huwa|hiya|hum|qul|qad|law|laka|lahu|bika|anta|ana|kun|kullu)\b)"%MK,_part,t)
    t=re.sub(rf"(?<![\w‘’'\-%s])([WwBbLlKk][ai])(l|{S2})-(?=(?:\2|[ʿʾ]|[A-Za-z%s]))"%(MK,MK),lambda m:m.group(1)+'-'+m.group(2)+'-' if m.group(2)=='l' or t[m.end():].lower().startswith(m.group(2)) else m.group(0),t)
    t=re.sub(rf"(?<![\w‘’'\-%s])([Ff])i(l|{S2})-(?=[A-Za-zʿʾ%s])"%(MK,MK),lambda m:m.group(1)+'ī '+m.group(2)+'-' if m.group(2)=='l' or t[m.end():].lower().startswith(m.group(2)) else m.group(0),t)
    t=re.sub(rf"(?<![\w‘’'\-%s])([Ff])i (?={ARTW}|{AW})"%MK,lambda m:m.group(1)+'ī ',t)
    return t
def _abd(m):
    # Abdul-Qaadir, Abdul Basit, Abdur-Rahman: the servant of the Name, two words
    s=sun(m.string[m.end():m.end()+3]); return 'ʿ'+m.group(1)+' a'+(s or 'l')+'-'
HOLD='\ue000'
SKIP=re.compile(r"\((?:ra|RA|as|AS|saw|SAW)\)|\b[a-z]{2}[-_][A-Z]{2}\b|https?://\S+|www\.\S+|\]\([^)]*\)|%(?:\d+\$)?(?:l{0,2}[du@]|\.\d+f)|\{[A-Za-z‘’]+\||\{[^{}\s|]*\}|\b[\w.]+@[\w.]+|\b\w+\.(?:com|org|net|io)\b\S*")
CONTEXT=[]   # (compiled regex with group w, marked)
OWNED=[]     # literal phrases left exactly as they are
LETTERCTX=re.compile(r'(?i)sa+ki?nah|\bmeem|tanween|\bletters?\b|ghunnah|idgha+m|mushaddadah|shaddah|qalqalah|ikhfa|iqla+b|idha+r|makhraj|tajweed')
log=None
def mark_word(w,after_article,text,start,at_start):
    lead=re.match(f"^[{QUOTES}]*",w).group(0); trail=re.search(f"[{QUOTES}]*$",w).group(0)
    core=w[len(lead):len(w)-len(trail)] if len(lead)<len(w) else ''
    if not core: return w
    poss=re.search(r"['’][sS]$",core); tail=''
    if poss: tail=core[poss.start():]; core=core[:poss.start()]
    if re.search('[āīūḥṣḍṭẓʿʾĀĪŪḤṢḌṬẒ]',core) or re.search('[āīūḥṣḍṭẓʾĀĪŪḤṢḌṬẒ]',w): return w
    if re.search('[À-ɏḀ-ỿ]',core): return w
    low=core.lower()
    if low in NOTARABIC or ENGLISH_END.search(low) or glued(core): return w
    if low in PLAIN and not (low=='khattab' and after_article) or low in ('al','el','a','an','as','at','ad','ar','az','ash','i','u') : return w
    upper=len(core)>1 and core.isupper()
    if low in ALIAS and re.search('[a-z][A-Z]',core): return lead+case(core,ALIAS[low])+tail+trail
    if low.endswith('s') and low[:-1] in ALIAS and re.search('[a-z][A-Z]',core): return lead+case(core,ALIAS[low[:-1]])+'s'+tail+trail
    if re.search(r'[a-z][A-Z]',core) and not re.fullmatch(r"[A-Za-z](?:[a-z‘’']|[HSTZ]|D|Dh)*",core): return w
    isarab=False
    if (low in ENG or low in ('noon','loot','hood','meen')) and not re.search('[a-z][HSTDZ]',core):
        ok= low in ALWAYS or after_article or (core[0].isupper() and low in CAPS and not upper) or (upper and (low in ALWAYS or low in CAPS)) or (lead[-1:] in "‘ʿ" and lead and low in CAPS)
        if low=='noon': ok=bool(LETTERCTX.search(text))
        if not ok: return w
    cand=core if not upper else core.lower()
    # the word with the marks round it, then without
    m=lookup(lead[-1:]+cand+trail[:1]) if (lead or trail) else None
    m=m or (lookup(cand+trail[:1]) if trail else None) or lookup(cand)
    plural=''
    if m is None and low.endswith('s') and len(low)>3 and not T.english(low):
        m=lookup(cand[:-1]); plural='s' if m else ''
    if m is None:
        if upper and re.search('AA|EE|OO',core) and not re.search(r'([AEIOU])\1\1',core) and not T.english(low) and low not in OLDNULL and low not in NOTARABIC and not ENGLISH_END.search(low):
            m=mechanical(low)
            if m:
                if log is not None: log['mech'][core]+=1; log['mechm'][core]=m.upper()
                return (lead[:-1] if lead[-1:] in "‘’" and lead else lead)+m.upper()+tail+trail
        if INFO.search(core) and not upper and not T.english(low) and low not in OLDNULL:
            m=mechanical((lead[-1:] if lead[-1:] in "‘’" else '')+core+(trail[:1] if trail[:1] in "‘’" and False else ''))
            if log is not None and m: log['mech'][core]+=1; log['mechm'][core]=m
            if m: 
                r=(lead[:-1] if lead[-1:] in "‘’" and lead else lead)+m+tail+trail
                return r
        # a word no list knows keeps its letters, with its marks as the app writes them now
        if re.search("[‘’][a-zA-Z]" if upper else "[‘’][a-z]",core) and not re.search("(?i)(?:n[’]t|[a-z][’](?:ll|re|ve|d|m|clock|all|er|am))$",core) and low not in OLDNULL:
            m=core.replace('‘','ʿ').replace('’','ʾ')
            if log is not None: log['mech'][core]+=1; log['mechm'][core]=m
            if not tail and trail[:1]=='’' and lead[-1:] not in ('‘',"'"): trail='ʾ'+trail[1:]
            return lead+m+tail+trail
        return w
    if lead[-1:] in ('‘','ʿ') and m[0].lower() in 'aiuāīū': m='ʿ'+m     # the ʿayn was written, whatever the list has for the letters after it
    # which quote marks belonged to the word
    out=m
    if upper: out=m.upper() if not plural else m.upper()+'S'
    else: out=case(core,m)+plural
    if lead and m[0] in 'ʿʾ' and not (lead[-1] in "‘'" and trail and trail[-1] in "’'" and m[-1] not in 'ʿʾ'):
        lead=lead[:-1]
    if trail and m[-1] in 'ʿʾ': trail=trail[1:] if not (lead and lead[-1] in "‘'") else trail
    if log is not None: log['conv'][(core,m+plural)]+=1; log['ex'].setdefault((core,m+plural),text[max(0,start-30):start+len(w)+30].replace('\n',' '))
    return lead+out+tail+trail
PHR = {}; FIRST = {}; QUOTED = {}
class AsIs(str):
    """A form a rule settled down to its capital: never re-cased."""
def setphrases(d):
    PHR.clear(); FIRST.clear(); QUOTED.clear(); QUOTED.update({k:v for k,v in d.items() if k[0]=='“'}); PHR.update({v:v for v in d.values() if ' ' in v}); PHR.update(d)
    for k in PHR:
        m=WORD.search(k)
        if m and m.start()==0: FIRST.setdefault(m.group(0),[]).append(k)
    for v in FIRST.values(): v.sort(key=len,reverse=True)
def phrases(t,hold):
    """A recited phrase quoted inside a sentence is written the way its own line is."""
    for k,v in QUOTED.items():
        if k in t: t=t.replace(k,hold(v))
    out=[];pos=0
    for m in WORD.finditer(t):
        if m.start()<pos: continue
        for lead in ('',):
            w=m.group(0); at=m.start()
            k=next((k for k in FIRST.get(w,()) if t.startswith(k,at) and not re.match(r"[\w‘’'\-]*[\w]",t[at+len(k):])),None)
            if k is None and w[0] in "‘’'":
                k=next((k for k in FIRST.get(w[1:],()) if t.startswith(k,at+1) and not re.match(r"[\w‘’'\-]*[\w]",t[at+1+len(k):])),None); at+=1
        if k is None: continue
        out.append(t[pos:at]); out.append(hold(PHR[k])); pos=at+len(k)
    out.append(t[pos:]); return ''.join(out)
def mark_text(text):
    held=[]
    def hold(s):
        held.append(s); return HOLD+chr(0xE100+len(held)-1)+HOLD
    if len(text)>0:
        text0=text
    t=SKIP.sub(lambda m:hold(m.group(0)),text)
    t=_ROOT.sub(lambda m:hold(_root(m)),t)     # a root's r- before ṭ is a letter, not an article to join (s-r-ṭ)
    if PHR: t=phrases(t,hold)
    for p in OWNED: t=re.sub(re.escape(p),lambda m:hold(m.group(0)),t)
    for rx,form in PHRASES:
        def say(m):
            f=form(m) if callable(form) else form; w=m.group(0)
            if len(w)>3 and w.isupper(): return hold(f.upper())
            c=next((ch for ch in w if ch.isalpha()),'a')
            return hold(case('Xx',f) if c.isupper() else f)
        t=rx.sub(say,t)
    for rx,form in CONTEXT:
        def sub(m):
            a,b=m.span('w'); w=m.group('w'); s=m.group(0); o=m.start()
            f=form(m) if callable(form) else form
            if f is None: return s
            return s[:a-o]+hold(f if isinstance(f,AsIs) or callable(form) and (' ' in f or '-' in f) else case(w.strip(QUOTES),f))+s[b-o:]
        t=rx.sub(sub,t)
    out=[];pos=0
    toks=list(WORD.finditer(t))
    res=[]
    for i,m in enumerate(toks):
        w=m.group(0); prevc=t[m.start()-1:m.start()]
        after=False
        if prevc=='-' and i and toks[i-1].end()==m.start()-1 and ART.match(toks[i-1].group(0).lstrip(QUOTES)): after=True
        at_start=not t[:m.start()].strip(' “"\'(*•-') or re.search(r'[.!?:\n]\s*[“"\'(*]*$',t[:m.start()]) is not None
        joins=t[m.end():m.end()+1]=='-' and WORD.match(t,m.end()+1) and ART.match(w.lstrip(QUOTES)) and re.match("(?i)(?:fi|bi|wa|li|ka|fa)",w)
        res.append(w if joins else mark_word(w,after,t,m.start(),at_start))
        if after:
            a=ART.match(toks[i-1].group(0).lstrip(QUOTES)); nw=res[-1].lstrip("‘’'“")
            if nw!=w or re.search('[āīūḥṣḍṭẓʿʾĀĪŪḤṢḌṬẒ]',nw) or lookup(w):
                s=sun(nw); base=res[i-1]; L=a.group(2)
                if s and nw[:1] not in 'ʿʾ' and not (re.match(r'(?i)(?:wa|fa)-?$',t[max(0,toks[i-1].start()-3):toks[i-1].start()]+toks[i-1].group(0)[:-1]) and COMMAND.match(nw)):   # the lām of command never joins
                    new=s.upper() if L.isupper() and len(base)>1 and base.isupper() else s
                    if L.lower()=='l' or new.lower()!=L.lower(): res[i-1]=base[:len(base)-len(L)]+new
    for m,r in zip(toks,res):
        out.append(t[pos:m.start()]); out.append(r); pos=m.end()
    out.append(t[pos:]); t=particles(''.join(out))
    t=re.sub(r'\b(a[ṣḍṭẓ]-)([ṢḌṬẒ])(?=\w*(?:[aiu]|ūnā)\b)',lambda m:m.group(1)+m.group(2).lower(),t)
    t=re.sub(r'\bA([ṢḌṬẒ])-(?=[ṢḌṬẒ][a-zāīū])',lambda m:'A'+m.group(1).lower()+'-',t)
    t=re.sub(HOLD+'(.)'+HOLD,lambda m:held[ord(m.group(1))-0xE100],t)
    t=re.sub(r'ʿ([Aa]bd)[uia](l|r|s|sh|ṣ|n|ẓ|ḍ|ṭ|t|d|z)[- ](?=[ʿA-ZĀĪŪḤṢḌṬẒ])',_abd,t)
    return t

# ------------------------------------------------------------------ context: one spelling, two words
def _t(w):
    """A regex for a word written with single or doubled vowels, plain or capital heavy letters."""
    sw={'a':'a{1,2}','A':'Aa?','i':'(?:i|ee|ii)','I':'(?:I|Ee)','u':'(?:u|oo|uu)','U':'(?:U|Oo)'}
    return ''.join(sw.get(c,(f'[{c}{c.upper()}]' if c in 'hsdtz' and i else re.escape(c))) for i,c in enumerate(w))
C=lambda rx,form,fl=0: CONTEXT.append((re.compile(rx,fl),form))
LET=r"(?:(?<=\ba )|(?<=\ban )|(?<=\bthe )|(?<=\bor )|(?<=\band )|(?<=\bthat )|(?<=\bthis )|(?<=\bno )|(?<=\bof )|(?<=\bsmall )|(?<=\bround )|(?<=\blong )|(?<=\bheavy )|(?<=\blight )|(?<=\bthin )|(?<=\bsakin )|(?<=\bmadd )|(?<=\bdoubled )|(?<=\bresting )|(?<=\bsilent )|(?<=\bhidden )|(?<=\bplain )|(?<=\btied )|(?<=\bnext )|(?<=\bto )|(?<=\bletter )|(?<=\bletters )|(?<=\bwith )|(?<=\binto )|(?<=\bbefore )|(?<=\bafter )|(?<=[“\"(])|^)"
END=r"(?![\w‘’'\-])"
def beforeenglish(m):
    rest=m.string[m.end():]; k=re.match(r"s?[ ]+([A-Za-z‘’'\ue000\-]+)",rest)
    if not k: return True
    n=k.group(1).strip("‘’'").lower()
    if re.match("[‘ʿ]",k.group(1)) or re.search("[a-z][HSTD]",k.group(1)): return False
    return n!='' and '\ue000' not in n and (n in ENG or T.english(n)) and n not in('la','man','min','ma','lam','hum','anna','mina','ya','fa','kana','ala','in')
# the letters by name
for w,m in (('Taa','tāʾ'),):
    C(rf"\b(?P<w>[Tt]aa?)(?= [Mm]ar[Bb]uu?[TtHh]|\s[Mm]arboo[Tt]ah| [Mm]arbutah?)",m)
for w,m in (('yaa','yāʾ'),('ya','yāʾ'),('raa','rāʾ'),('ra','rāʾ'),('haa','hāʾ'),('ha','hāʾ'),('taa','tāʾ'),('ta','tāʾ'),('baa','bāʾ'),('ba','bāʾ'),('faa','fāʾ'),('fa','fāʾ'),
            ('waaw','wāw'),('waw','wāw'),('laam','lām'),('lam','lām'),('meem','mīm'),('noon','nūn'),('seen','sīn'),('sheen','shīn'),('saad','ṣād'),('daad','ḍād'),('daal','dāl'),('dhaal','dhāl'),
            ('jeem','jīm'),('qaaf','qāf'),('kaaf','kāf'),('khaa','khāʾ'),('thaa','thāʾ'),('zaa','zāy'),('zaay','zāy')):
    if w in ('waaw','waw','laam','meem','dhaal','jeem','qaaf','kaaf','raa','yaa','baa','faa','khaa','thaa','zaay','daal','daad','haa','taa'):
        C(rf"(?<![\w‘’'\-])(?P<w>{w})s?{END}" if w not in ('waaw','waw') else rf"(?<![\w‘’'])(?P<w>{w}){END}",m)
    elif w=='seen':
        C(rf"(?:(?<=\ba )|(?<=\bthe )|(?<=\bsmall )|(?<=\band )|(?<=\bor )|(?<=\bread ))(?P<w>seen)(?= (?:marks|over|Read|above|below|or|and(?! (?:the )?unseen)|with|on|is|is a|merges)|[.,:;)]|$)",m)
    elif w=='noon':
        C(rf"(?<=\bhidden )(?P<w>noon)",m)
    else:
        C(LET+rf"(?P<w>{w}){END}",(lambda f:lambda mm: f if beforeenglish(mm) else None)(m))
for w,m in (('Yaa','yāʾ'),('Raa','rāʾ'),('Baa','bāʾ'),('Waaw','wāw'),('Waw','wāw'),('Laam','lām'),('Meem','mīm'),('Noon','nūn'),('Seen','sīn'),('Sheen','shīn'),('Saad','ṣād'),('Daad','ḍād'),('Daal','dāl'),
            ('Dhaal','dhāl'),('Jeem','jīm'),('Qaaf','qāf'),('Kaaf','kāf'),('Khaa','khāʾ'),('Faa','fāʾ'),('Thaa','thāʾ'),('Zaay','zāy'),('Zaa','zāy'),('Dhaa','ẓāʾ')):
    C(rf"(?<![\w‘’'\-])(?P<w>{w}){END}(?!=)"+(r"(?! is at the (?:top|foot|bottom))(?!\)\*?\*?:)(?!\):)" if w=='Noon' else ''),m)
# The rules of the ten name the ه of a pronoun and the ت al-Bazzi doubles.
C(r"\b(?:Joining|[Dd]amm?ah? on) the (?P<w>Haa)\b",'hāʾ'); C(r"\bDoubling a (?P<w>Taa)\b",'tāʾ'); C(r"\bThe (?P<w>saad) is said\b",'ṣād')
C(r"(?<![\w‘’'\-])(?P<w>Taa)(?![\w‘’'\-=])",'ṭāʾ')
C(r"(?<![\w‘’'\-])(?P<w>Haa)(?= \(ه\)|,? (?:the )?[Pp]ointer| of )",'hāʾ')
C(r"(?<![\w‘’'\-])(?P<w>Haa)(?![\w‘’'\-=])",'ḥāʾ')
C(r"\b(?P<w>alef)s?\b",'alif'); C(r"\b(?P<w>Alef)s?\b",'alif')
# hamzah the letter, Hamzah the reader
NAMEH=r"(?= (?:ibn|bin|Ibn|az\b|az-|al-Z|and al-K|and al-‘?A|reads?\b|recite|pronounce|was called|\(may|\(Kufah|among|also read|and Khalaf|and Ya|and Abu|and Hisham|and Hishaam|believed|who|with waqf|at a stop|makes|does\b|and others|was one)|’s|'s|, killed|, al-K|, al-A|, Khalaf|, Abu|, who|, close|, his|, one of|\*\*,)"
C(rf"\b(?P<w>Hamzah?){NAMEH}",'ḥamzah')
C(r"(?:(?<=\bibn )|(?<=\bIbn )|(?<=\bAbu )|(?<=\bAbi )|(?<=\bfrom )|(?<=\ban )|(?<=[a-z], )|(?<=\band )|(?<=\bby )|(?<=\bon )|(?<=\bfor )|(?<=\bto )|(?<=\bof )|(?<=\bal-)|(?<=\bwith )|(?<=\*\*)|(?<=\bthat )|(?<=\bwhen )|(?<=\bthrough )|(?<=\bkilled )|(?<=\bsent out )|(?<=, as ))(?P<w>Hamzah?)\b(?! (?:Below|Comes|That|and the Madd|on (?:a|an|Alif)\b|In|in the|appears|begins))",'ḥamzah')
C(r"\b(?P<w>[Hh]amzah?)(?=s?\b)",'hamzah'); C(r"\b(?P<w>HAMZAH)(?= IBN| BIN)",'ḥamzah'); C(r"\b(?P<w>HAMZAH?)\b",'hamzah')
# natural madd
C(rf"(?i)\bmadd (?:at-)?(?P<w>[tT]a+b(?:i|ee)['‘’]?(?:i|ee))\b",'ṭabīʿī')
C(r"\b(?P<w>Tabee['‘’]?ee|Tabi['‘’]i)(?= [Mm]add)",'ṭabīʿī')
# words with two readings (from the old tool, and more)
C(rf'{_t("Akhbar")} al-(?P<w>{_t("Ahad")})\b','āḥād'); C(rf'\b(?P<w>{_t("ahad")}|{_t("Ahad")})(?=\s+(?:report|hadith|narration|chain)s?\b)','āḥād')
C(rf'\b(?:is|are|called|each) (?P<w>{_t("ahad")})\b','āḥād'); C(rf'\((?P<w>{_t("ahad")})\)','āḥād'); C(rf'\b(?P<w>{_t("ahad")}|{_t("Ahad")})(?=\*{{0,2}} \(آحَاد\))','āḥād')
C(rf'\b(?P<w>{_t("Ahad")})(?= is (?:a count|not a grade|proof))','āḥād')
C(rf'\b(?P<w>{_t("Ayat")}|{_t("ayat")}|AYAT|AAYAT)(?= [Aa]l-{_t("Kursi")}| AL-KURSI| ul-Kursi)','āyat')
C(rf'\b(?P<w>{_t("Ali")}|Aal|Aali|Al-i)(?= [‘\']?{_t("Imran")}| [‘\']?Imraan)','āli'); C(r'\b(?P<w>Aal|Al)(?= (?:Muhammad|Ibrahim|Imran|Bayt|al-Bayt|ash-Shaykh))','āl')
C(rf'\*\*(?P<w>{_t("Alim")})(?= \(عَالِم\))','ʿālim'); C(rf'(?<![A-Za-z\-])(?P<w>{_t("amin")}|{_t("Amin")})(?! (?:al|ibn|as|ar|at)\b)\b','āmīn')
C(rf'(?i)\b(?P<w>{_t("amir")})(?= al-Mu[’\']?min| of |s? al-Hajj)','amīr'); C(r'(?i)\b(?P<w>ameer)s?\b','amīr')
C(rf'{_t("Wafayat")} al-(?P<w>{_t("A‘yan")})','aʿyān')
C(rf'\b[Aa]l-(?P<w>{_t("Baqi")})(?=[‘’\'])','baqīʿ'); C(rf'\b[Aa]l-(?P<w>{_t("Baqi")})\b(?![‘’\'])','bāqī')
C(rf'read it (?P<w>{_t("farihin")}), with a long a','fārihīn')
C(rf'\b(?:ibn|bin|Umm|Ibn|Bahz ibn) (?P<w>{_t("Hakim")})\b','ḥakīm'); C(rf'\b[Aa]l-(?P<w>Hakim)\b(?=[ ,.;:)’\'](?!.{{0,20}}(?:Wise|wisdom)))','ḥākim')
C(rf'\b(?:entrusted|and) (?P<w>{_t("Hamid")})(?= with a pledge| kept)','ḥāmid')
C(rf'\b[Tt]he (?P<w>{_t("Haram")})\b','ḥaram'); C(rf'(?i)\b(?P<w>{_t("haram")})(?= with sacred)','ḥaram'); C(rf'(?i)plural of (?P<w>{_t("haram")})','ḥaram'); C(rf'\b(?P<w>{_t("Haram")})(?= [Aa]sh-{_t("Sharif")}| of {_t("Makkah")})','ḥaram')
C(rf'\b[Aa]l-(?P<w>{_t("Hira")})\b','ḥīrah')
C(rf'\b(?P<w>{_t("Malik")}|{_t("malik")})(?=[ -](?:ul-|al-)?[Mm]ulk)','mālik'); C(rf'\b(?:[Aa]l-|Abdul-?)(?P<w>{_t("Malik")}|{_t("malik")})\b(?!ul)','malik')
C(rf'\b(?P<w>{_t("maliki")})(?=\*{{0,2}} \(مَلِكِ\)|\*{{0,2}}, “King)','maliki'); C(rf'\b(?P<w>{_t("Maliki")}|{_t("maliki")})(?= [Yy]awm(?!i d-dīn” \(King))','māliki')
C(r"\b(?P<w>[Dd]a{1,2}r)(?=[’'‘]? [Tt]a[‘'’]?a{1,2}r[uo])",'darʾ')   # Ibn Taymiyyah's Darʾ, not a house
C(r"\b(?P<w>[Mm]uqri)(?=[’'])",'muqriʾ')
C(r"\b(?P<w>[Ii]shba)(?=[’'])",'ishbāʿ'); C(r"\b(?P<w>Yasa)(?=[’'])",'yasaʿ'); C(r"\b(?P<w>Wara)(?=’ means)",'warāʾ'); C(r"\b(?P<w>Sayyi)(?=[’'])",'sayyiʾ'); C(r"\b[Aa]l-(?P<w>[‘']?Awja{1,2})(?=[’'])",'ʿawjāʾ')
C(r"\b(?P<w>maaliki)\b",'māliki')   # the Owner of 1:4; the school is always written with a capital
C(r'\b(?P<w>Seerat|Sirat|SiraaT)(?= ar-[Rr]asool| ar-[Rr]asul)','sīrat'); C(r'\b(?P<w>Sifaa?t)(?= Salaa?t)','ṣifat')
C(rf'{_t("Fath")} al-(?P<w>{_t("Qadir")})','qadīr'); C(rf'(?:\b[Aa]l-|Abdul-)(?P<w>{_t("Qadir")})\b(?! (?:al-)?Jeel)','qādir')
C(rf'(?<![A-Za-z\-])(?P<w>{_t("rahim")})\b','raḥim'); C(rf'\b[Aa]r-(?P<w>{_t("Rashid")})\b','rashīd')
C(rf'(?<![A-Za-z\-])(?P<w>{_t("shahid")})\b(?= of |s? al-{_t("Hadith")})','shāhid')
C(r'\b(?P<w>Hajar)(?=,? (?:and (?:Isma|Ishmael|her)|ran|was|the mother|mother|in the valley|\())','hājar'); C(r'(?:(?<=wife )|(?<=mother )|(?<=and )|(?<=Sarah and ))(?P<w>Hajar)\b(?! al-)','hājar')
C(r'(?i)\bTaha\b (?=Ha)',"ṭā") if False else None
C(r'(?i)\b(?:s[uū]ra[ht]?s?) (?P<w>Saa?d)\b','ṣād'); C(r'\b(?P<w>Sad)(?=,? \(?38[:)])','ṣād'); C(r'(?:(?<=[Uu]thman )|(?<=[Uu]thmaan ))(?P<w>Taha)\b','ṭāhā'); C(r'\b(?P<w>Ta)(?=[- ]Ha\b)','ṭā'); C(r'(?:(?<=\bTa-)|(?<=\bTa )|(?<=\ue000-)|(?<=\ue000 ))(?P<w>Ha)\b(?! ?[A-Z]?[a-z]{3})','hā')
C(r'(?<=\bYa[- ])(?P<w>Sin|Seen|Siin)\b','sīn'); C(r'(?<=\bYA[- ])(?P<w>SIN|SEEN)\b','sīn'); C(r'\b(?P<w>Y[aA])(?=[- ]\ue000)','yā'); C(r'\b(?P<w>Ya)(?= [A-Z])','yā'); C(r'\b(?P<w>Tariq)(?= ibn| Ibn)','ṭāriq'); C(r'(?<![Aa]t-)\b(?P<w>tariq)\b','ṭarīq')
C(r"\b[Aa]l-(?P<w>[‘']?Ala)\b(?!’)",'ʿalāʾ'); C(r"\bibn al-(?P<w>[‘']?Ala[’']?)",'ʿalāʾ')
# published translations quoted in the app keep their translators' spelling
OWNED+=['Yaseen, Yasin, Bakara, Rehman','Yaseen 9']     # what a reader types
OWNED+=['sent it down as an Arabic Qur’an','certainly made the Qur’an easy',"does not recite Qur'an in a nice voice",'Take, [O, Muhammad], from']
OWNED+=['D. Fard','Fard Muhammad','Fard was Allah','Fard was God','Fard teaches','Har Rai','NASA','Suleiman Hani','Mani, the third-century','by Tilawa','mustafa0x','Saheeh International','Sahih International','Noor International Center','The Clear Quran','Mustafa Khattab','Dr. Mustafa Khattab','Abubakr Elmallah','Al-Islam','Al-Adhan','Al-Quran','Al Islam','Al Adhan','Al Quran','Hamza Roberto Piccardo','Roberto Piccardo','Hamza Butur',
 'Pickthall','Yusuf Ali','Muhammad Asad','Muhsin Khan','Taqi Usmani','Taqi-ud-Din al-Hilali','Hilali','Irfan Shahid','Shahid, Irfan','Quran.com','Sunnah.com','IslamQA','Noble Quran','Yaqeen Institute','Bayyinah','Al Jazeera','Nouman Ali Khan','Omar Suleiman','Yasir Qadhi',
 'Tarteel','Muslim World League','Open-Hadith-Data by Muhammad Hashim','Umm al-Qura University','Moonsighting Committee','Ali Quli Qarai','Muhammad Taqi-ud-Din','Tariq Ramadan','Fazlur Rahman','Elijah Muhammad','Abdul Haleem','M.A.S. Abdel Haleem','Ibn Warraq','Ahmed Deedat','Zakir Naik','Hamza Yusuf','Hamza Tzortzis','Mufti Menk','Malcolm X','Muhammad Ali Jinnah','destitute of Sara','Tilawa','Ahmed Ali','Abdul Majid Daryabadi','Muhammad Sarwar','M. H. Shakir','M.H. Shakir','Mohammed Habib Shakir','Maarif Ul Quran','Maarif-ul-Quran','Jamil Hammoudeh','Khaled Hosny','Dawah and Guidance Association','font Amiri','Amiri Quran','Amiri,','Amiri font','Amiri (','Amiri typeface']
# lam, "did not" (لَمۡ), is two short letters, not the letter lām: "jazm after lam", "lam (did not)", "lam yaqul". Only
# where the text is about the verb after it, and never after an article or a word that describes a letter. It comes first,
# before the rules that read a bare "lam" as the letter.
_DIDNOT=re.compile(r"(?i)\bdid not\b|\bjazm\b|\blamm(?:aa|ā)\b|\blan\b|\bthe stop\b|\bboth verbs\b")
def _lam(m):
    before=m.string[:m.start('w')]
    if re.search(r"(?i)\b(?:the|a|an|this|that|every|each|sakin|sākin|moon|sun|heavy|light|\w+['’]s)\s+$",before): return None
    return AsIs(m.group('w')) if _DIDNOT.search(m.string) else None
CONTEXT.insert(0,(re.compile(r"(?<![\w‘’'ʿʾ\-])(?P<w>[Ll]am)(?![\w‘’'ʿʾ\-])"),_lam))
_AL=r"(?:Allaah|Allah)"
FIRSTRULES=[]
C0=lambda rx,form,fl=0: FIRSTRULES.append((re.compile(rx,fl),form))
# headings in capitals
C0(r"\bMAdd (?P<w>TAABI[‘’']I)",AsIs('ṬABĪʿĪ')); C0(r"\b(?P<w>MAdd)\b",AsIs('MADD')); C0(r"\b(?P<w>WAS-SIFAAT)\b",AsIs('WA-Ṣ-ṢIFĀT'))
C0(r"\b(?P<w>[Aa][Hh]san)\b",'aḥsan')
# the word for "in", never what a butcher or a physician is paid
C0(r"(?<!butcher’s )(?<!butcher's )(?<!only )(?<!entry )(?<!\ba )(?<!the )\b(?P<w>[Ff]ee)\b(?! (?:for|of|is not|paid))",'fī')
C0(r"(?<=al-)(?P<w>Yazidi)\b",'yazīdī')      # the reader; the Yazidis are a people
C0(r"\bfoo, (?P<w>faa)\b",'fā'); C0(r"\b(?P<w>foo)\b",'fū')
C0(r"(?<![\w‘’'])-(?P<w>haa|naa|maa|kaa)\b",lambda m:m.group('w')[0]+'ā')
C0(r"حمٓ becomes (?P<w>haa)\b",'ḥāʾ'); C0(r"share the (?P<w>haa) shape \(ج",'ḥāʾ'); C0(r"أَصۡحَـٰب the (?P<w>haa)\b",'ḥāʾ'); C0(r"\blight (?P<w>haa) after a heavy",'ḥāʾ')
C0(r"(?i)sounds like (?P<w>haa)\b",'hāʾ'); C0(r"\bRead as (?P<w>Haa)\b",'hāʾ'); C0(r"\b(?P<w>[Hh]aa?|[Yy]aa?) \+ (?=[‘’']?(?:ay|ant|ul|Ib|Ad|\\u))",lambda m:m.group('w')[0].lower()+'ā')
C0(r"(?:lets out a|laughs at a) (?P<w>ha)\b",'hā')
_L={'alif':r'al[ie]f','lām':'laa?m','mīm':'m(?:i|ee)m','rā':'raa?','ṣād':'saa?d','kāf':'kaa?f','hā':'haa?','yā':'yaa?','ʿayn':"[‘']?a[iy]n",'ṭā':'taa?','sīn':'s(?:i|ee)n','ḥā':'haa?','qāf':'qaa?f'}
for _s in ('alif lām mīm ṣād','alif lām mīm rā','alif lām mīm','alif lām rā','kāf hā yā ʿayn ṣād','ṭā sīn mīm','ṭā sīn','ḥā mīm ʿayn sīn qāf','ḥā mīm','ʿayn sīn qāf','yā sīn','ṭā hā'):
    _w=_s.split()
    def _letters(m,_w=_w):
        got=re.split(r'([ -]|, )',m.group('w')); return ''.join(case(g,_w[i//2]) if i%2==0 else g for i,g in enumerate(got))
    C0(r"(?<![\w‘’'\-])(?P<w>"+r"(?:[ -]|, )".join(_L[x] for x in _w)+r")(?![\w‘’'\-])",_letters,re.I)
C0(r"\b(?:[Aa]b[uiaūīā]|[Ii]bn|[Bb]in|[Bb]an[uiūī]|Umm|and) (?P<w>[‘'’]?Amr)\b(?! verb)",'ʿamr'); C0(r"\b(?P<w>[‘'’]?Amr) (?=ibn\b|bin\b|b\. |an-|al-)",'ʿamr'); C0(r"\b[Ii]bn al-(?P<w>[‘'’]?Aa?[sS])\b",'ʿāṣ')
C0(r"\b(?P<w>Zakariyy?a{1,2})(?![\w’'])",'zakariyyā')
MIDDAY=re.compile(r"(?i)\b(?:(?:at|before|until|till|past|around|by|towards?|solar|true|high|local|about|from|midday|after|just|leaves|reaches) noon\b(?! (?:s[aā]+kin|with|suk|mush|and (?:the |a )?m[iīe]))|noon (?:prayer|sun|rest|nap|hour|time|shadow|heat|today|is (?:at the |overhead))|morning, noon|noon (?:and|or|to|until) (?:evening|sunset|night|midnight|the middle))|Dhun-?\s?Noon")
LETTERTALK=re.compile(r"(?i)[\u0621-\u064a]|letter|vowel|doubled|\bhum|merg|tongue|\bnose|\bdots?\b|\blips?\b|m[iīe]{1,2}m\b|l[aā]{1,2}m\b|tanw|tanween|shadd|suk[uū]n|sukoon|\bkasr|\bdamm|\bfath|ḍamm|fatḥ|harf|ḥarf|plural|dual|emphasis|count")
def _noon(m):
    t=m.string
    a=t[max(0,m.start()-14):m.end()+16]
    return None if MIDDAY.search(a) or not LETTERTALK.search(t) else 'nūn'
C0(r"\b(?P<w>[Nn]oon)(?=s?\b)",_noon)
# letters in English sentences
C0(r"(?<![\w’'\-])(?P<w>Bab)(?!\w)",'bāb'); C0(r"\b(?P<w>QURAAN)(?=['’]S)",'quran'); C0(r"(?i)\ba (?P<w>sad) with a shade",'ṣād'); C0(r"(?i)\bthin (?P<w>ra) and",'rāʾ'); C0(r"\b(?P<w>Murad)(?=, then Qaran)",'murād')
C0(r"\b(?P<w>[Ss]ura(?:t|h|at))(?= (?:[Aa](?:l|n|r|s|sh|d|dh|t|th|z|S|D|T|Sh|Dh|Th|N|R|Z)-|Yusuf|Yunus|Hud\b|Maryam|Ibrahim|Nuh\b|Muhammad|Luqman|Qaf|Sad\b|Ya|Ta|Ghafir|Fussilat|Fatir|Saba|Quraysh|Ali|‘?Abasa))",lambda m:'sūrat' if m.group('w')[-2:]=='at' else 'sūrah'); C0(r"\b[Ii]bn (?P<w>[‘'’]?A{1,2}mir)\b",'ʿāmir'); C0(r"(?<=[Dd]hun-)(?P<w>Noon)\b",'nūn'); C0(r"(?<=\btha, )(?P<w>noon)\b",'nūn'); C0(r"\b(?P<w>[Nn]oon)(?= s[aā]kin)",'nūn'); C0(r"(?<=\bba, )(?P<w>ta)(?=, tha)",'tāʾ'); C0(r"(?<=, )(?P<w>tha)(?=, n[uū]n|, noon)",'thāʾ'); C0(r"\((?P<w>ha['’])(?= al-k)",'hāʾ'); C0(r"(?<![\w’'\-])(?P<w>ya|ra)(?= (?:after a|saghi|version|sa[gG]))",lambda m:m.group('w')[0]+'āʾ'); C0(r"\blike (?P<w>ta)(?=, d[aā]l)",'tāʾ'); C0(r"\b(?P<w>[Nn]oon)(?=s\b)",'nūn')
C0(r"(?<![\w’'])(?:[Aa]|[Nn]o|[Oo]ne|[Tt]wo|[Tt]he|[Ii]ts|[Tt]heir|[Hh]er|[Hh]idden|[Ll]ight|[Cc]lear|[Ww]ritten|[Ss]topped|[Ss]ame|[Ll]ast|[Ss][aā]kin|[Ff]rom|[Oo]r|[Aa]nd|[Tt]ha|[Ww]e:) (?P<w>[Nn]oon)(?=s?\b)",lambda m:None if MIDDAY.search(m.string[max(0,m.start()-14):m.end()+16]) and 'from noon to' not in m.string else 'nūn')
C0(r"(?i)(?<![\w’'])(?:moon|sun|command|s[aā]kin|tip-only|doubled|one|two|five|which|half-said|surviving|stopped|opposite|vowelless|rhyming in|is|because|particle|verb) (?P<w>lam)(?=s?\b(?! (?:do|does|with|for|and)\b))(?=(?!.*with the present in the))",'lām')
C0(r"\b(?P<w>lam)(?= shams| qamar|: the lam)",'lām')
C0(r"(?i)(?<![\w’'])(?:s[aā]kin|soft|pronoun|feminine|any|l[iī]n|leen|superscript|open|light|heavy|doubled|written|dropped|first|last|for|in|into|the|a|small|from|tell|and|or|ba[’']?|b[aā]ʾ|ta|tha|j[iī]m,?|kha|is|now|two|single|spread|natural|final|second|specific|vowelled|against|its|stopped|connecting|this|that|d[aā]l,?|l[aā]m,?|w[aā]w,?|alif,?|dh[aā]l,|where|wrong) (?P<w>ra|ya|ta|ha|kaf|ba|fa|tha|kha|dal)(?=(?<=kaf)s\b|(?<=dal)s\b|(?![\w])(?![‘’'`](?!s\b)))(?!-)(?-i:(?! (?:ll|bb|[A-Z])))(?!, never)",lambda m: None if re.match(r" (?:ab|bunayya|ban|sul|daw|ayy)",m.string[m.end():],re.I) else {'ra':'rāʾ','ya':'yāʾ','ta':'tāʾ','ha':'hāʾ','kaf':'kāf','ba':'bāʾ','fa':'fāʾ','tha':'thāʾ','kha':'khāʾ','dal':'dāl'}[m.group('w').lower()])
C0(r"(?<![\w’'\-])(?P<w>[Yy]a)(?= s[aā]kin|, sākin)",'yāʾ'); C0(r"(?<![\w’'\-])(?P<w>[Yy]a)(?= (?:abati|bunayya|baniyya|[A-ZĀĪŪʿ]))",'yā')
C0(r"\bwith (?:a|the) (?P<w>sad)(?= \(?(?:ص|shaded))",'ṣād'); C0(r"\band [Tt]he (?P<w>sad)(?= shaded)",'ṣād'); C0(r"\b[Ss]mall (?P<w>sin)\b",'sīn'); C0(r"\b[Tt]he (?P<w>sin) and sad words",'sīn'); C0(r"\bs[iī]n and (?P<w>sad) words",'ṣād')
C0(r"\bz[aā]y, (?P<w>sin) and shin\b",'sīn'); C0(r"\bs[iī]n and (?P<w>shin)\b",'shīn'); C0(r"\ba (?P<w>shin)(?=,? \(?from shad)",'shīn')
C0(r"(?<![\w‘’'\-])(?P<w>(?:[Yy]a|[Bb]a|[Hh]a|[Tt]a|[Ff]a|[Rr]a|kha|tha)['’])(?=[\s.,;:)])",lambda m: None if "‘"+m.group('w')[:2] in m.string else case(m.group('w'),{'y':'yāʾ','b':'bāʾ','h':'hāʾ','t':'tāʾ','f':'fāʾ','r':'rāʾ','k':'khāʾ'}[m.group('w')[0].lower()] if m.group('w')[:3]!='tha' else 'thāʾ'))
C0(r"(?i)\bKita{1,2}b (?P<w>al-Said)\b",lambda m:'Aṣ-Ṣayd'); C0(r"(?i)\bKita{1,2}b al-(?P<w>Hammam)\b",'ḥammām'); C0(r"(?i)\bKita{1,2}b al-(?P<w>A[iy]man)\b",'aymān'); C0(r"\b(?P<w>Wal-Imarah)\b",lambda m:'Wa-l-Imārah')
C0(r"\b(?P<w>[Qq]isas)\b(?! al-)",'qiṣāṣ'); C0(r"\b(?P<w>[Qq]isas)\b(?= al-)",'qiṣaṣ'); C0(r"\b(?P<w>Qasas)(?= \(Retaliation)",'qiṣāṣ'); C0(r"\b[Aa]l-(?P<w>Wara')(?![a-z])",'waraʿ'); C0(r"\b[Aa]l-(?P<w>Fara')(?![a-z])",'faraʿ')
C0(r"\b(?P<w>Amir) (?=ibn\b|bin\b)",'ʿāmir'); C0(r"\b(?P<w>Hajar)(?=['’]s (?:search|run|walk|trust|story))",'hājar')
C0(r"\b(?P<w>Zul-?kifl)\b",lambda m:'Dhul-Kifl'); C0(r"\b(?P<w>Zul-Qarna[iy]n)\b",lambda m:'Dhul-Qarnayn'); C0(r"\b(?P<w>(?:Aa?ya{1,2}tul|A[ya]*yat-al|ayat al)-?[ ]?Kursi+)\b",lambda m:'Āyat al-Kursī')
C0(r"\b(?P<w>Laylat?-?tul-Qadr|La[iy]latul-Qadr|La[iy]lat-ul-Qadr)\b",lambda m:'Laylat al-Qadr'); C0(r"\b(?P<w>Huquq-al-Ibad)\b",lambda m:'Ḥuqūq al-ʿIbād')
C0(r"\b(?P<w>dha)(?= lladh)",'dhā'); C0(r"\b(?P<w>A[Dd]-Daa?rr)\b",lambda m:'Aḍ-Ḍārr')
C0(r"(?P<w>ʿaqib)(?=\** \(عَقِب)",'ʿaqib')      # the heel; ʿāqib is the one who comes after
C0(r"(?<!\w)(?P<w>['‘’][Aa]rid)\b(?!['’])",'ʿāriḍ')      # the madd: without its apostrophe it is the English word
C0(r"\b[Bb]an[iī] (?P<w>Israel)\b",'isrāʾīl'); C0(r"\b(?P<w>[Bb]ani)(?= (?:Adam|Isra|an-|al-|as-))",'banī'); C0(r"(?i)(?<![\w’'\-])(?P<w>ya)(?= (?:bani|abaana|abāna|abana)\b)",'yā')
C0(r"\b(?P<w>Al-Lu'lu'i|al-Lu'lu'i)\b",lambda m:m.group('w')[:3]+'Luʾluʾī'); C0(r"\b(?P<w>rji'i)\b",'rjiʿī'); C0(r"\b(?P<w>i'tu)\b",'iʾtu'); C0(r"\b(?P<w>mu'minan)\b",'muʾminan'); C0(r"\b(?P<w>yu[’']min[uū]n)\b",'yuʾminūn')
C0(r"\b(?P<w>[Ww]a['’]l)-(?=[^\W\d_ʿʾ])",lambda m:m.group('w')[0]+'a-l'); C0(r"\b(?P<w>Ba'ath)\b",'baʿth')
C0(r"(?<!Bible calls )(?<!Bible call )(?<!prophets include )(?<!inherits )(?<!guilt of )(?<!cross: )(?<!KJV\)\. )\b(?P<w>Adam)\b(?! is “the son of God”)(?! and Eve\b)(?! \(Romans)",'ādam'); C0(r"\b(?P<w>ADAM)\b",'ādam')
C0(r"\b(?P<w>Dhul Qi['’]dah)\b",lambda m:'Dhul-Qaʿdah'); C0(r"\b(?P<w>Dhul Hijjah)\b",lambda m:'Dhul-Ḥijjah'); C0(r"\b(?P<w>Jumada al-Thani)\b",lambda m:'Jumādā al-Ākhirah'); C0(r"\b(?P<w>Shah Wali['’]?ullah)\b",lambda m:'Shāh Waliyyullāh')
C0(r"\b(?P<w>[Zz]aa?['’‘]id(?:ah)?)\b",lambda m:m.group('w')[0]+'āʾid'+('ah' if m.group('w').endswith('ah') else '')); C0(r"\b[Mm]add (?P<w>[Tt]abee|[Tt]abii?)\b(?!['’‘])",'ṭabīʿī'); C0(r"\b(?P<w>[Mm]utataa?bi['’‘])",lambda m:m.group('w')[0]+'utatābiʿ'); C0(r"\b(?P<w>[Ii]ltiqaa?)(?= as-)",'iltiqāʾ'); C0(r"\b(?P<w>[Mm]utataa?bi)\b",'mutatābiʿ')
C0(r"(?<![\w’'‘ʿ])(?P<w>[‘’'ʿ]?Amma)\b(?=[ .,;:)]|$)",lambda m:'ʿAmma' if m.group('w')[0] in "‘’'ʿ" or re.search(r"(?i)(?:juz[’'ʾ]?|surah|sūrat|part|the) $",m.string[max(0,m.start()-8):m.start()]) else None)
C0(r"\b(?P<w>[Bb]i-?[Gg]hunnah)\b",lambda m:('Bi-' if m.start()==0 else 'bi-')+('Ghunnah' if ('G' in m.group('w') or 'B' in m.group('w')) else 'ghunnah'))
C0(r"\b(?P<w>Qāla Alam)\b",lambda m:'Qāla Alam')
C0(r"(?i)\b(?:light|read as|end of|for|letters?,|dāl,|daal,|it;) (?P<w>seen)(?= and (?:taa|tāʾ)| merges|, (?:and )?(?:noon|nūn|sheen|shīn)|,? and (?:noon|nūn)| it stays| keeps it|$)",'sīn'); C0(r"\bfatḥ?t?ha?h? on the (?P<w>seen)\b",'sīn')
C0(r"(?<![\w’'])(?P<w>[Ss]heen)(?=\)| lets the air| joins|, the)",'shīn'); C0(r"(?i)de-nasali[sz]ed (?P<w>noon)\b",'nūn'); C0(r"\bIBN (?P<w>NOON)\b",'nūn'); C0(r"\b(?:thick|faint) (?P<w>lam)\b",'lām')
C0(r"\bas did (?P<w>dal)(?= and dh)",'dāl'); C0(r"\bz[aā]a?y, (?P<w>sin)(?= and sh[iī]n)",'sīn')
C0(r"\b(?P<w>[Ww]a[ -][Aa]sh-hadu)\b",lambda m:m.group('w')[0]+'a-ashhadu'); C0(r"(?<![\w-])(?P<w>[Aa]sh-hadu)\b",'ashhadu')
C0(r"\b(?P<w>[Uu]lu(?:l|'l|’l)[ -][‘'’ʿ]?[Aa]zm)\b",lambda m:m.group('w')[0]+'lul-ʿ'+('A' if 'A' in m.group('w')[1:] else 'a')+'zm'); C0(r"\bAl-(?P<w>Usaira)\b",lambda m:'ʿUsayrah')
C0(r"\b(?P<w>[Hh]amzat(?:ul|u al|u l|ul|)[ -](?:al-)?(?:[Ww]aSl|[Ww]asl|[Ww]aṣl))\b",lambda m:m.group('w')[0]+'amzat al-'+('W' if re.search('[ -]W|-W',m.group('w')) else 'w')+'aṣl'); C0(r"\b(?P<w>HAMZAT(?:UL)?[ -](?:AL-)?WA[SṢ]L)\b",lambda m:'HAMZAT AL-WAṢL')
C0(r"\b(?P<w>[Hh]amzatul[ -](?:[Qq]a[tTṭ][’'ʿ]?|[Qq]a[tTṭ]))(?![a-z])",lambda m:m.group('w')[0]+'amzat al-'+('Q' if 'Q' in m.group('w') else 'q')+'aṭʿ'); C0(r"\b(?P<w>HAMZATUL[ -]QA[TṬ]['’ʿ]?)(?![A-Z])",lambda m:'HAMZAT AL-QAṬʿ')
C0(r"\b(?P<w>Sal[ao]waa?tun)\b",'ṣalawātun'); C0(r"(?i)(?P<w>[‘'’]al-?allah)\b",lambda m:'ʿala llāh'); C0(r"\b(?P<w>[Jj]azaa?kallaahu|[Jj]azaa?kallahu)\b",lambda m:m.group('w')[0]+'azāka llāhu'); C0(r"\b(?P<w>[Jj]azaa?killaa?hu)\b",lambda m:m.group('w')[0]+'azāki llāhu'); C0(r"\b(?P<w>[Jj]azaa?kumullaa?hu)\b",lambda m:m.group('w')[0]+'azākumu llāhu')
C0(r"(?<![\w‘’'\-])(?P<w>hasan)(?![\w’'\-])",'ḥasan'); C0(r"\b(?P<w>Islamiyyah)\b",'islāmiyyah'); C0(r"\b(?P<w>Islamiyya)\b",'islāmiyyah')
# end
C0(r"\b(?P<w>[Mm]im)(?=s?\b)(?! amma)",'mīm')
C0(r"\b(?P<w>[Nn]un)(?=s?\b)",lambda m:None if re.search(r"(?i)\bmonks?\b|\bconvents?\b|\bpriests?\b",m.string) else 'nūn')
C0(r"(?<![\w’'])(?:[Tt]he|[Aa]|[Ee]very|[Oo]ther|\w+['’]s|[Ss]olar|[Ll]unar|[Dd]oubled|[Ll]ight|[Hh]eavy|[Nn]o|[Ee]ach|[Ss]mall|[Ff]irst|[Ss]econd|[Ii]ts|[Tt]his|[Tt]hat|[Ss]ilent|[Cc]lear) (?P<w>[Ll]am)(?=s?\b(?! (?:makes|negat|takes|turns|says|puts|cuts|y[a-z])))",'lām')
C0(r"\b[Ss]mall (?P<w>seen)\b",'sīn'); C0(r"\b[Tt]he (?P<w>seen) (?=of [\u0621-\u064a]|under|at the end|doubles)",'sīn'); C0(r"\bon the (?P<w>sin) and the l",'sīn')
C0(r"\bthen (?P<w>ya)(?=[.,;:!?)]|$)",'yāʾ'); C0(r"\b[Tt]hree (?P<w>ya)\b",'yāʾ')
C0(r"\b(?:[Tt]he|pronoun|root|both|final) (?P<w>ha)(?=(?:['’]s)? (?:of|connects|does|audible|is|on|in|stays|takes)|['’]s\b)",'hāʾ')
C0(r"(?<![\w‘’'\-])(?P<w>[btrf]a[’'])(?= (?:from|or|at|and|with|is|in)\b)",lambda m:m.group('w')[0]+'āʾ')
C0(r"\b(?P<w>[Ii]dh-har)\b",'iẓhār'); C0(r"\b(?P<w>[Tt]as-h(?:ee|i)l)\b",'tas-hīl'); C0(r"\b(?P<w>am['’‘]amta)\b",'amʿamta')
C0(r"(?<=l-)(?P<w>Qur[’'‘]?a{1,2}n)\b",'qurʾān')
C0(r"(?<![\w\-])(?P<w>Qur[’'‘]a{1,2}n)(?=(?:ic)?\b)",'quran')
C0(r"\b(?P<w>[Ll]am)(?= (?:ya|yu|ta|tu|na|nu)[a-z])",'lam'); C0(r"\b(?P<w>[Ss]ama)(?=[‘ʿ])",'samāʿ'); C0(r"\b(?P<w>BANI)\b",'banī')
C0(r"(?<![\w‘’'\-])(?P<w>Seen)(?= (?:in|by|from|as|with|on|at|through|together|today|again|or heard|point|over|against|beside)\b)",lambda m:'Seen' if not re.search("[ء-ي]|letter",m.string) else None)
# verbs and small words the grammar lessons teach, beside a longer word with the same letters
def _verb(form):
    """The verb in lower case inside a sentence, though its typed first letter (D for ḍ) was a capital."""
    return lambda m: AsIs(form[0].upper()+form[1:]) if not m.string[:m.start()].strip(' “"(*') or re.search(r"[.!?:\n]\s*[“\"(*]*$",m.string[:m.start()]) else AsIs(form)
C0(r"\b(?P<w>na[Ss]ara)\b",'naṣara'); C0(r"\b(?P<w>Daraba)\b",_verb('ḍaraba')); C0(r"\b(?P<w>Hasiba)\b",_verb('ḥasiba'))
C0(r"(?P<w>\bya[‘’'ʿ]budu)\b",'yaʿbudu'); C0(r"(?P<w>[‘ʿ]allama)\b",'ʿallama'); C0(r"(?P<w>[‘ʿ]Allama)\b",'ʿallama')
C0(r"(?<![\w‘’'\-])-(?P<w>hinna|kunna)\b",lambda m:m.group('w')); C0(r"\b(?P<w>[Mm]a[‘’ʿ]a)(?![\w‘’'])",'maʿa')
C0(r"\bsaid short: “(?P<w>fil)”",'fil'); C0(r"\b(?P<w>[Ff]il-)(?=[A-Za-z\ue000])",lambda m:m.group('w')[0]+'i l-'); C0(r"\b(?P<w>fillaa?h)\b",'fi llāh')
C0(r"(?<![\w’'])(?P<w>'ala)(?= (?:[^\W\d_]|[‘ʿ\ue000]))",'ʿalā'); C0(r"\b(?P<w>isma)\b(?![‘’'])",'isma'); C0(r"\b(?P<w>illallaa?h)\b",'illā llāh'); C0(r"\b(?P<w>illallaa?hu)\b",'illā llāhu')
C0(r"\b(?P<w>billaa?h)\b",'bi-llāh'); C0(r"\b(?P<w>billati)\b",'bi-llatī'); C0(r"\b(?P<w>asif)\b",'asif'); C0(r"\b(?P<w>Asif)(?=, grieved)",'asif')
C0(r"(?i)(?<![\w-])(?P<w>alam)(?= (?:nash|ta[‘'’ʿ]?lam|tara|yaj|yaʿ|ya‘))",lambda m:m.group('w')[0]+'-lam'); C0(r"\bas a word, (?P<w>alam)\b",lambda m:'a-lam'); C0(r"\b(?P<w>Sama)(?=, Yajur)",'sama'); C0(r"\b(?P<w>Qanat)\b",'qanāh'); C0(r"\b(?P<w>ghina)(?=, need)",'ghinā')
C0(r"\b(?:[Ii]bn|[Bb]in|[Aa]b[iuīū]) (?P<w>Hatim)\b",'ḥātim')
def _surahof(name):
    def say(m):
        w=m.group('w'); lead=w.split(' ')[0]; up=w.isupper()
        return case(lead,'sūra'+lead[-1].lower())+' '+(name.upper() if up else name)
    return say
C0(r"(?i)\b(?P<w>s[uū]ra[ht] (?:T[aā]h[aā]|Ṭāhā|[TṬ][aā][- ]H[aā]))\b",_surahof('Ṭā-Hā')); C0(r"(?i)\b(?P<w>s[uū]ra[ht] (?:Ya{1,2}-?s(?:i|ee)n|Yāsīn|Y[aā][- ]S[iī]n))\b",_surahof('Yā-Sīn'))
_named=lambda name:lambda m:None if len(m.string)<8 or 'letters' in m.string or m.string[m.start()-1:m.start()]=='“' else name
C0(r"(?<![\w-])(?P<w>T[aā][ -]H[aā])(?![\w-])",_named('Ṭā-Hā')); C0(r"(?<![\w-])(?P<w>Ṭā Hā)(?![\w-])",_named('Ṭā-Hā')); C0(r"(?<![\w-])(?P<w>Y[aā][ -]S[iī]n)(?![\w-])",_named('Yā-Sīn'))
C0(r"\b(?:Ibaa?nah|Ibānah) (?P<w>an)(?= [A-Z])",'ʿan'); C0(r"(?<![\w-])(?P<w>[Ff]i)(?= [A-ZʿĀ][a-zāīūḥṣḍṭẓ]+)",'fī'); C0(r"\b(?P<w>Add Ay)\b",lambda m:'ʿAdd Āy'); C0(r"\b(?P<w>wa ilaykal-ma[SṣsṢ](?:ee|ī)r)\b",lambda m:'wa-ilayka l-maṣīr')
C0(r"\b(?P<w>wa Wajh)(?= at-)",lambda m:'wa-Wajh'); C0(r"\b(?P<w>Wa kallama ?(?:All|ll|Ll)(?:aa|ā|a)hu M(?:oo|ū|u)s(?:aa|ā|a) takl(?:ee|ī)m(?:aa|ā|a))\b",lambda m:'Wa-kallama llāhu mūsā taklīmā'); C0(r"\bAhlan (?P<w>wa sahlan)\b",lambda m:'wa-sahlan'); C0(r"\bwa[ -](?P<w>qinaa)\b",'qinā'); C0(r"\b(?P<w>wa raḍū)\b",lambda m:'wa-raḍū'); C0(r"\b(?P<w>wa innamā likulli)\b",lambda m:'wa-innamā li-kulli')
C0(r"\b(?P<w>la)(?= mis(?:aa|ā)s| il(?:aa|ā)ha[,.])",'lā'); C0(r"\b(?P<w>La)(?= A[sṣSṢ]la Lahu)",'lā')
C0(r"(?i)\bqu[tṭ]b (?P<w>jad)\b",'jad'); C0(r"\bMunfasil and (?P<w>tabi'i)\b",'ṭabīʿī'); C0(r"\bAl-(?P<w>Mubdi)(?![\w‘’'ʿʾ])",'mubdiʾ'); C0(r"(?<=so )(?P<w>Diyaa)\b",'ḍiyāʾ')
C0(r"(?:Sin|Sīn|\ue000), (?P<w>Saa?d)(?=,? and Q)",'ṣād'); C0(r"\b(?P<w>A{1,2}li)(?= Yaa?s(?:ee|i)n)",'āli'); C0(r"\bZub[ae][iy]r (?P<w>[‘'’ʿ]?Ali Za[’'ʾ]?[iy])\b",lambda m:'ʿAlī Zaʾī'); C0(r"\b(?P<w>Bash(?:sh)?aa?r [‘'’ʿ]?Aww?aa?d(?: Ma(?:arouf|[‘'’ʿ]?r(?:oof|uf)))?)\b",lambda m:'Bashshār ʿAwwād'+(' Maʿrūf' if ' Ma' in m.group('w') else ''))
C0(r"\b[Aa]ll[aā]humma (?P<w>[Ss]alli)\b",lambda m:AsIs('ṣalli')); C0(r"\b(?P<w>[Aa]llahummaj[‘'’]alhu [Ss]ayyiban)\b",lambda m:m.group('w')[0]+'llāhumma jʿalhu ṣayyiban'); C0(r"\blaka (?P<w>[Ss]umtu)\b",lambda m:AsIs('ṣumtu')); C0(r"\bwa[ -](?P<w>[Hh]usni) (?=[‘'’ʿ]?ib)",lambda m:AsIs('ḥusni'))
C0(r"\b(?P<w>[Mm]a sha['’] Allah)\b",lambda m:m.group('w')[0]+'ā shāʾa llāh'); C0(r"\b(?P<w>[Ii]n sha['’] Allahu)\b",lambda m:m.group('w')[0]+'n shāʾa llāhu'); C0(r"\b(?P<w>[Ii]n sha['’] Allah)\b",lambda m:m.group('w')[0]+'n shāʾa llāh')
C0(r"“(?P<w>Maliki yawmid-deen)”",lambda m:'Maliki yawmi d-dīn'); C0(r"“(?P<w>Maliki)(?= yawmi d-dīn” \(King)",'maliki'); C0(r"“(?P<w>Maaliki yawmid-deen)”",lambda m:'Māliki yawmi d-dīn'); C0(r"\b(?P<w>innahu [‘'’]amila ghayra Salih)\b",lambda m:'innahū ʿamila ghayra ṣāliḥ')
C0(r"\b(?P<w>haya sharahaya)\b",lambda m:'hayā sharāhiyā'); C0(r"\b(?P<w>ahya sharahiya)\b",lambda m:'ahyā sharāhiyā')
C0(r"\b(?P<w>wa Ahlih)\b",lambda m:'wa-Ahlih'); C0(r"\b(?P<w>wa Sunanihi)\b",lambda m:'wa-Sunanihi'); C0(r"\b(?P<w>fi) (?=Ajwibat)",'fī'); C0(r"\bMashy (?P<w>ila)\b",'ilā')
C0(r"\b[Aa]l-(?P<w>Arba['’])(?=[;,. )]|$)",lambda m:'Arbaʿ'); C0(r"\b(?P<w>saj['’])",lambda m:'sajʿ'); C0(r"\b(?P<w>mala[’'])(?=,)",lambda m:'malaʾ'); C0(r"\b(?P<w>[Ff]ana[’'])",lambda m:m.group('w')[0]+'anāʾ')
C0(r"\b(?P<w>Murid)(?=\*{0,2} \(مُرِيد\))",'murīd'); C0(r"\bclan of (?P<w>Murad)\b",'murād'); C0(r"\b(?P<w>Taj)(?= ad-)",'tāj'); C0(r"\b(?:[Tt]he|THE) (?P<w>B[Aa][Bb])(?=, [B\ue000]| \(|\b(?= (?:claimed|was|and|himself)))",'bāb'); C0(r"(?i)\bsmall (?P<w>waw)\b",'wāw')
C0(r"\b(?P<w>Ba)(?= \(ب\)|, it is read)",'bāʾ'); C0(r"(?i)\btanw[ei]{1,2}n (?P<w>damm)\b",'ḍamm'); C0(r"\b(?P<w>ramaD)\b",lambda m:'ramaḍ'); C0(r"\b(?P<w>[Yy]aa)(?= ayyuh)",'yā'); C0(r"\bbetween (?P<w>yaa)(?= and a noun)",'yā'); C0(r"\b(?P<w>yaa)(?= \+)",'yā')
C0(r"\b(?P<w>Al Arnaut)\b",lambda m:'al-Arnāʾūṭ'); C0(r"\b(?P<w>Adil)(?= Murshid)",'ʿādil'); C0(r"\b(?P<w>Bashar Awad Ma(?:arouf|[‘'’]?roof))\b",lambda m:'Bashshār ʿAwwād Maʿrūf'); C0(r"\b(?P<w>Mahmoud Khaleel Al-Hussary)\b",lambda m:'Maḥmūd Khalīl Al-Ḥuṣarī')
C0(r'(?P<w>\b[AĀ]m(?:ee|i|ī)n)(?= (?:honey|gave))', 'Amīn')
C0(r"(?i)\b(?P<w>tabarra)(?=\*{0,2} \(تَ)",'tabarrī'); C0(r"\b(?P<w>Tawalla)(?= / )",'tawallī'); C0(r"\b(?P<w>Mukhtalif al-hadith)\b",lambda m:'Mukhtalif al-Ḥadīth')
CONTEXT[:0]=FIRSTRULES
C(r"\b(?P<w>[Aa]f[‘'’ʿ]al)\b",'afʿal')
C(r"\b(?:Abd|‘Abd|ʿAbd|‘?Ubayd|ʿUbayd|‘?Ubaid|Amat) (?P<w>Alla{1,2}h)\b",'allāh')
C(r"(?<![\w‘’'\-])(?P<w>aa)(?![\w‘’'\-])",'ā'); C(r"(?<![\w‘’'\-])(?P<w>ee)(?![\w‘’'\-])",'ī'); C(r"(?<![\w‘’'\-])(?P<w>oo)(?![\w‘’'\-])",'ū')
C(r"(?<![\w‘’'\"“\-])(?P<w>ii)(?![\w‘’'\"”\-])",'ī'); C(r"(?<![\w‘’'\"“\-])(?P<w>uu)(?![\w‘’'\"”\-])",'ū'); C(r"(?<!\w)(?P<w>ʾaa)(?!\w)",'ʾā')
C(r"\b(?:[HḤ]af[sSṣ]|Khalaf|Warsh|[DḌ][uoū]{1,2}r[iīe]+|Shu[‘ʿ]?bah|Q[aā]+l[uoū]+n|S[uoū]+s[iīe]+|Bazz[iīe]+|Qunbul|Hish[aā]+m|Dhakw[aā]+n|Khall[aā]+d|[HḤ][aā]+rith|Ward[aā]+n|Jamm[aā]+z|Ruways|Raw[hHḥ]|Is[hḥ][aā]+q|Idr[iīe]+s) (?P<w>an) (?=\ue000|[‘'ʿ]?[AĀI]|N[aā]|[HḤ]|al-|Ya|Kh)",'ʿan')
PHRASES=[(re.compile(a,re.I),b) for a,b in [
 (r"\bsubhaa?n?a?[- ]?(?:ll|All)aa?hil?[- ]l?-?[‘'’]?a(?:zee|dhee|zi|dhi)m\b",'subḥāna llāhi l-ʿaẓīm'),(r"\balif laaam meeem\b",'alif lāāām mīīīm'),(r"\bBah[aā][’'ʾ]?u[’'ʾ]?ll[aā]h\b",'bahāʾullāh'),
 (r"\bsubhaa?n[- ]?"+_AL+r"i\b",'subḥāna llāhi'),(r"\bsubhaa?na?[- ]?"+_AL+r"\b",'subḥāna llāh'),
 (r"\b(?:al-?|al )hamdu? ?li-?l{1,2}aa?h\b",'al-ḥamdu li-llāh'),(r"\b(?:al-?|al )hamdu? ?li-?l{1,2}aa?hi\b",'al-ḥamdu li-llāhi'),
 (r"\b"+_AL+r"u akbar\b",'Allāhu akbar'),(r"\bastaghfiru?[- ]?l{0,2}"+_AL+r"\b",'astaghfiru llāh'),(r"\bastaghfirullaa?h\b",'astaghfiru llāh'),
 (r"\bin ?shaa? ?[’']?"+_AL+r"\b",'in shāʾa llāh'),(r"\bmaa? ?shaa? ?[’']?"+_AL+r"\b",'mā shāʾa llāh'),
 (r"\bbismi ?llaa?h\b",'bismi llāh'),(r"\bbismi ?llaa?hi\b",'bismi llāhi'),(r"\bbismi ?llaa?hir?[- ]r-?rahmaa?nir?[- ]r-?rahee?i?m\b",'bismi llāhi r-raḥmāni r-raḥīm'),
 (r"\bl[a]{1,2} il[a]{1,2}ha ill?a[- ]?(?:ll|"+"All"+r")aa?h\b",'lā ilāha illā llāh'),(r"\bl[a]{1,2} il[a]{1,2}ha ill?a[- ]?(?:ll|All)aa?hu\b",'lā ilāha illā llāhu'),
 (r"\bl[a]{1,2} hawla wa ?l[a]{1,2} quwwata ill[a]{1,2} billaa?h\b",'lā ḥawla wa-lā quwwata illā bi-llāh'),
 (r"\bsall[a]{1,2}[- ]?(?:ll|All)aa?hu [‘'’]?alayhi wa[- ]?sallama?\b",'ṣallā llāhu ʿalayhi wa-sallam'),
 (r"\bra(?:di|dhi)y?a?[- ]?(?:ll|All)aa?hu [‘'’]?an(hu|haa?|hum|humaa?)\b",lambda m:'raḍiya llāhu ʿan'+{'hu':'hu','ha':'hā','haa':'hā','hum':'hum','huma':'humā','humaa':'humā'}[m.group(1).lower()]),
 (r"\bas+[- ]?sala{1,2}mu [‘'’]?alaykum\b",'as-salāmu ʿalaykum'),(r"\bas+[- ]?sala{1,2}mu [‘'’]?alaikum\b",'as-salāmu ʿalaykum'),
 (r"\bjaz[a]{1,2}k[- ]?(?:um)?(?:ll|All)aa?hu? khayran?\b",'jazāka llāhu khayran'),
 (r"\ba[‘'’]?[uo]{1,2}dhu billaa?h\b",'aʿūdhu bi-llāh'),(r"\ba[‘'’]?[uo]{1,2}dhu billaa?hi mina?[- ]a?sh-?shayt[a]{1,2}ni?r?[- ]r-?raj[ei]{1,2}m\b",'aʿūdhu bi-llāhi mina sh-shayṭāni r-rajīm'),
]]
PHRASES+=[(re.compile(r'(?<![\w-])'+re.escape(b)+r'(?![\w-])',re.I),lambda m:m.group(0)) for b in dict.fromkeys(b for _,b in PHRASES if isinstance(b,str))]
IDS=re.compile(r'^(?!(?:al|as|ad|an|ar|at|az|ash|adh|ath)-[A-Za-z])[a-z0-9_]+(?:[.\-_:/][A-Za-z0-9_\-%@]+)+$|^[a-z]+[A-Z]\w*$')
_mt=mark_text
# the old opening quote
_LEAD={'ad':'ʿād','aad':'ʿād','ala':'ʿalā','an':'ʿan','ani':'ʿani','awl':'ʿawl','alayhim':'ʿalayhim','alayhi':'ʿalayhi','alayh':'ʿalayh','alay':'ʿalay','arshi':'ʿarshi',
 'aqev':'ʿaqev','asinu':'ʿasinu','alima':'ʿalima','adad':'ʿadad','alaqin':'ʿalaqin','abada':'ʿabada','umr':'ʿumr','uqdah':'ʿuqdah','aajiz':'ʿājiz','awdah':'ʿawdah','aakif':'ʿākif',
 'aammat':'ʿāmmat','aam':'ʿām','amal':'ʿamal','adl':'ʿadl','ashur':'ʿāshūr','aashur':'ʿāshūr','ushaira':'ʿushayrah','azm':'ʿazm','alaykum':'ʿalaykum','alallah':'ʿala llāh','abdullah':'ʿabdullāh','umar':'ʿumar','uthman':'ʿuthmān','ali':'ʿalī','amr':'ʿamr','aishah':'ʿāʾishah'}
_LEADS=re.compile(r"(?<![\w])[‘`](?P<w>"+"|".join(sorted(_LEAD,key=len,reverse=True))+r")(?![^\W\d_])",re.I)
_TAILS=[(re.compile(a),b) for a,b in [(r"‘(?=ʿ)|(?<=ʿ)[‘`]",''),(r"\bsa‘(?!\w)",'ṣāʿ'),(r"\bSa‘(?!\w)",'Ṣāʿ'),(r"\b([Aa])t-([Tt])amanu‘",r'\1t-\2amānuʿ'),(r"\b(?:bid|biD)‘(?!\w)",'biḍʿ'),(r"\bBi[dD]‘(?!\w)",'Biḍʿ'),
 (r"\bat-T[aā]li‘",'aṭ-Ṭāliʿ'),(r"\bal-Isba‘",'al-Iṣbaʿ'),(r"\bManna‘",'Mannāʿ'),(r"(?<!\w)‘id(?= \(| in the)",'ʿīd'),(r"(?<!\w)‘id(?=, promise)",'ʿid'),(r"\bja‘alana\b",'jaʿalanā'),(r"(?<=[^\W\d_])[‘`](?!`)",'ʿ')]]
def _oldquotes(t):
    if '‘' not in t and '`' not in t: return t
    for a,b in _TAILS: t=a.sub(b,t)
    return _LEADS.sub(lambda m:case(m.group('w'),_LEAD[m.group('w').lower()]),t)
# a root in Latin letters, "H-m-d": read off the Arabic beside it when there is any, else its own letters' marks
_LETTERS=dict(zip('ءأإؤئابتثجحخدذرزسشصضطظعغفقكلمنهوي',"ʾ ʾ ʾ ʾ ʾ ʾ b t th j ḥ kh d dh r z s sh ṣ ḍ ṭ ẓ ʿ gh f q k l m n h w y".split()))
_L=r"(?:Dh|[HSDTZ]|sh|th|dh|kh|gh|[a-zḥṣḍṭẓ]|[‘’'ʿʾ])"
_ROOT=re.compile(rf"(?<![\w‘’'ʿʾ\-]){_L}(?:-{_L}){{2,3}}(?![\w‘’'ʿʾ\-])(?=(?:\*{{0,2}} \((?P<ar>[ء-ي](?:[ \-][ء-ي]){{2,3}})\))?)")
_ROOTS={'h-m-d':'ḥ-m-d','s-l-h':'ṣ-l-ḥ'}
def _root(m):
    if m['ar']: return '-'.join(_LETTERS[c] for c in re.split('[ \\-]',m['ar']))
    w=m.group(0); return _ROOTS.get(w) or re.sub('Dh|[HSDTZ‘’\']',lambda c:{'Dh':'ẓ','H':'ḥ','S':'ṣ','D':'ḍ','T':'ṭ','Z':'ẓ','‘':'ʿ'}.get(c.group(0),'ʾ'),w)
def _roots(t): return _ROOT.sub(_root,t)
# an apostrophe left at the end of a word that has its marks: the hamza it stands for, or one too many
_END=re.compile(r"(?P<w>[^\W\d_]*[āīūḥṣḍṭẓʿʾĀĪŪḤṢḌṬẒ][^\W\d_]*)[’'](?![^\W\d_])")
def _hamza(t):
    def say(m):
        w=m['w']; before=t[:m.start()+1]
        if len(re.findall(r"‘|(?<![\w’])'(?=\w)",before))>len(re.findall(r"(?<=[^\s])[’'](?!\w)",before)): return m.group(0)     # it closes a quotation
        return w if w[-1] in 'ʿʾ' else w+'ʾ' if w[-1] in 'āīūaiu' else m.group(0)
    return _END.sub(say,t)
def _finish(t): return _hamza(_roots(_oldquotes(t)))
def mark_text(text):
    return text if IDS.match(text) and not _ROOT.fullmatch(text) else _finish(_mt(text))
# end of the old quote

setphrases(DATA["phrases"])

# The prayers' own names stay everyday English, like Quran and Makkah (Abu, 2026-12-22: "I'm afraid people will read
# it with a z instead of a Dh"): the six on the prayer list that would carry marks. Only as names in an English
# sentence. Inside an Arabic phrase they are Arabic, and keep theirs: Ṣalāt aḍ-Ḍuḥā, Sūrah al-Jumuʿah, wa-l-ʿaṣri.
PRAYERS = {"Ẓuhr": "Dhuhr", "ʿAṣr": "Asr", "ʿIshāʾ": "Isha", "Jumuʿah": "Jumuah", "Ḍuḥā": "Duha", "Shurūq": "Shurooq"}
PRAYERS.update({marked.upper(): plain.upper() for marked, plain in list(PRAYERS.items())})
_PRAYER = re.compile(rf"(?<![\w‘’'ʿʾ\-])(?:{'|'.join(PRAYERS)})(?![\wʿʾ\-])")


def everyday_prayers(text):
    """The text with the prayers' names as English readers know them."""
    return _PRAYER.sub(lambda m: PRAYERS[m.group(0)], text)


# A tab's name stays plain as well (Abu, 2026-12-23, of the tab bar: "adhan is with transliteration but not the other tabs
# no diacretics for that please"), in the bar and wherever the app names it: the Adhan tab, Adhan Stats, Adhan Settings.
# The call itself keeps its marks: Adhān Sound, Play Adhān.
_TAB = re.compile(r"\b(?:Adhān|ADHĀN)(?=(?: and Islam)? tabs?\b| (?:Tab|TAB|Settings|Stats|STATS|Tutorial|Resources)\b|, Quran, Hadith\b)")
# "Adhan" alone is the article's title and the call, so it keeps its marks; the code names the tab (`AppLanguage.adhanTab`).


def everyday_tabs(text):
    """The text with the Adhan tab's name as the tab bar writes it."""
    return _TAB.sub(lambda m: "ADHAN" if m.group(0).isupper() else "Adhan", text)


@functools.lru_cache(maxsize=None)
def mark(text):
    """A piece of English, with every Arabic word in it marked."""
    return everyday_tabs(everyday_prayers(LINES[text] if text in LINES else text if text in SETTLED else _settle(text, mark_text)))


def _settle(text, fn):
    """Marks until nothing more changes: a word marked first can show what the word beside it is."""
    for _ in range(3):
        new = fn(text)
        if new == text:
            break
        text = new
    return text


def mark_label(text):
    """Text known to be Arabic in Latin letters (a reading, a word card), even a single joined word."""
    text = DATA["readings"].get(text, text)
    return LINES[text] if text in LINES else text if text in SETTLED else _settle(text, lambda t: _finish(_mt(t)))


# An Arabic term a sentence quotes without its marks gets them, all but the sukoon. Left as they are: what a reader
# types into a search, the shapes of letters, the stop signs, and words the Quran's own text already marks.
_AR = "\u0620-\u0652\u0670-\u06D3"
# a text may write آ as one character or as two
_TERMS = {form: marked for k, marked in DATA["arabic"].items() for form in (k.replace("\u0622", "\u0627\u0653"), k)}
_ARABIC = re.compile(f"(?<![{_AR}])(?:" + "|".join(re.escape(k) for k in sorted(_TERMS, key=len, reverse=True)) + f")(?![{_AR}])")


def vowel(text):
    """The text with the marks of every Arabic term in `arabic`."""
    return _ARABIC.sub(lambda m: _TERMS[m.group(0)], text)


# --- the string catalog ----------------------------------------------------------------------------------------

# the reciters, by hand
# The name is stored in people's settings and history, so it stays; what is shown is its value in the catalog.
# Each follows the Arabic the recordings are published under.
RECITERS = {
    "Abdelmoujib Benkirane": "ʿAbd al-Mujīb Binkīrān",
    "Abdul Basit": "ʿAbd al-Bāsiṭ",
    "Abdul Rahman Al-Sudais": "ʿAbd ar-Raḥmān as-Sudays",
    "Abdullah Al Qarafi": "ʿAbdullāh al-Qarāfī",
    "Abdullah Al-Juhany": "ʿAbdullāh al-Juhanī",
    "Abdullah Al-Mattrod": "ʿAbdullāh al-Maṭrūd",
    "Abdullah Mohammed Hamid": "ʿAbdullāh Muḥammad Ḥāmid",
    "Abdulrahman Aloosi": "ʿAbd ar-Raḥmān al-ʿAwsī",
    "Abdurrasheed Sufi": "ʿAbd ar-Rashīd Ṣūfī",
    "Abu Bakr Al-Shatri": "Abū Bakr ash-Shāṭirī",
    "Addokali Muhammad Al-Alim": "Ad-Dūkālī Muḥammad al-ʿĀlim",
    "Ahmad Al-Ajmy": "Aḥmad al-ʿAjmī",
    "Ahmad Al-Nufais": "Aḥmad an-Nufays",
    "Ahmad Deban": "Aḥmad Dībān",
    "Ahmed Al-Trabulsi": "Aḥmad aṭ-Ṭarābulsī",
    "Al-Qari Yassin": "Al-Qāriʾ Yāsīn",
    "Al-Uyoun Al-Koshi": "Al-ʿUyūn al-Kūshī",
    "Alfateh Al-Zubair": "Al-Fātiḥ az-Zubayr",
    "Ali Al-Huthaifi": "ʿAlī al-Ḥudhayfī",
    "Ali Jaber": "ʿAlī Jābir",
    "Badr Al-Turki": "Badr at-Turkī",
    "Bandar Baleela": "Bandar Balīlah",
    "Hani Al-Rifai": "Hānī ar-Rifāʿī",
    "Hazza Al-Balushi": "Hazzāʿ al-Balūshī",
    "Hisham Al Haraz": "Hishām al-Harrāz",
    "Ibrahim Al-Dossary": "Ibrāhīm ad-Dawsarī",
    "Ibrahim Qushaydan": "Ibrāhīm Kushaydān",
    "Islam Sobhi": "Islām Ṣubḥī",
    "Karim Rajeh": "Kurayyim Rājiḥ",
    "Khalifa Al-Tunaiji": "Khalīfah aṭ-Ṭunayjī",
    "Maher Al-Muaiqly": "Māhir al-Muʿayqilī",
    "Mahmoud Al-Hussary": "Maḥmūd al-Ḥuṣarī",
    "Mahmoud Al-Sheimy": "Maḥmūd ash-Shīmī",
    "Mahmoud Ali Al-Banna": "Maḥmūd ʿAlī al-Bannā",
    "Marwan Al-Akri": "Marwān al-ʿAkrī",
    "Mishary Alafasy": "Mishārī al-ʿAfāsī",
    "Mohamed Al-Tablawi": "Muḥammad aṭ-Ṭablāwī",
    "Mohammad Al-Abdullah": "Muḥammad al-ʿAbdullāh",
    "Mohammad Dibirov": "Muḥammad Dibirov",
    "Muftah Alsaltany": "Miftāḥ as-Salṭanī",
    "Muhammad Abu Sneina": "Muḥammad Abū Sunaynah",
    "Muhammad Al-Amin Qeniwa": "Muḥammad al-Amīn Qunaywah",
    "Muhammad Al-Luhaidan": "Muḥammad al-Luḥaydān",
    "Muhammad Al-Minshawi": "Muḥammad al-Minshāwī",
    "Muhammad Ayyub": "Muḥammad Ayyūb",
    "Muhammad Jibreel": "Muḥammad Jibrīl",
    "Muhammad Sayed": "Muḥammad Sāyid",
    "Mustafa Ismail": "Muṣṭafā Ismāʿīl",
    "Noreen Mohammad Siddiq": "Nūrayn Muḥammad Ṣiddīq",
    "Okasha Kameny": "ʿUkāshah Kamīnī",
    "Omar Al-Qazabri": "ʿUmar al-Qazābrī",
    "Rachid Belalya": "Rashīd Balʿāliyah",
    "Rachid Ifrad": "Rashīd Ifrād",
    "Saad Al-Ghamdi": "Saʿd al-Ghāmidī",
    "Saud Al-Shuraim": "Suʿūd ash-Shuraym",
    "Tareq Daawob": "Ṭāriq Daʿʿūb",
    "Yasser Al-Dosari": "Yāsir ad-Dawsarī",
    "Yasser Al-Mazroyee": "Yāsir al-Mazrūʿī",
    "Younes Souilass": "Yūnus Uswayliṣ",
}
RECITER_STYLES = {"Murattal": "Murattal", "Mujawwad": "Mujawwad", "Muallim": "Muʿallim", "Special": "Special", "1387 AH": "1387 AH"}
# end reciters
PHRASES[:0] = [(re.compile(r"(?<![\w-])" + re.escape(name) + r"(?![\w-])"), spelled)
               for name, spelled in sorted(RECITERS.items(), key=lambda r: -len(r[0]))]
PHRASES[:0] = [(re.compile(r"(?<![\w-])" + re.escape(name) + r"(?![\w-])"), lambda m: m.group(0)) for name in RECITERS.values()]
CATALOG = ROOT / "Resources/Localizable.xcstrings"


def catalog_text(cat):
    return json.dumps(cat, ensure_ascii=False, indent=2, separators=(",", " : ")) + "\n"


def _mark_unit(node, fallback):
    """Marks every English value inside a localization (a plain value, or its plural forms). Returns how many."""
    changed = 0
    unit = node.get("stringUnit")
    if unit is not None:
        new = vowel(mark(unit.get("value", fallback)))
        if new != unit.get("value"):
            unit["value"] = new
            changed += 1
    for group in node.get("variations", {}).values():
        for form in group.values():
            changed += _mark_unit(form, fallback)
    for part in node.get("substitutions", {}).values():
        changed += _mark_unit(part, fallback)
    return changed


# Names the app stores plain and shows through the table (`markedName`, `localizedDisplay`), with no translation of
# their own. Each becomes a key for English alone; every other language keeps showing the name as it is stored.
ENGLISH_ONLY = ["After Salaah", "Miniature Yaa", "Miniature Waaw", "Alif Madd", "Yaa Madd", "Waaw Madd", "Small Alif Madd",
                "Small Yaa Madd", "Small Waaw Madd", "Alif MaqSuurah", "Alif MaqSuurah 2", "Alif MaqSuurah Madd", "Sukuun 1",
                "Sukuun 2"]


# One spelling, two words: as a key, and as a text of its own in an article, this is the reader, never the letter.
READERS = {"Hamzah": "Ḥamzah"}


def english_only():
    """`ENGLISH_ONLY`, every reciter with and without his style, and the twenty riwayat."""
    names = list(ENGLISH_ONLY)
    reciters = (ROOT / "iPhone/Quran/Models/QuranStructs.swift").read_text(encoding="utf-8")
    for name in re.findall(r'\bReciter\(name: "([^"]+)"', reciters):
        names += [name, re.sub(r" \([^)]*\)$", "", name)]
    model = (ROOT / "iPhone/Settings/Model/SettingsQuran.swift").read_text(encoding="utf-8")
    names += re.findall(r'static let \w+ = "([^"\n]+ an [^"\n]+)"', model)
    return list(dict.fromkeys(names))


def mark_catalog(cat, defaults={}):
    """Gives each key its marked English value; keys and translations are not touched. `defaults` holds the English
    of a key that is only a name ("madd.lin"), which the Swift source carries as its `defaultValue`."""
    changed = 0
    strings = cat["strings"]
    for name in english_only():
        if name not in strings and mark(name) != name:
            strings[name] = {"extractionState": "manual", "localizations": {}, "shouldTranslate": False}
            cat["strings"] = strings = dict(sorted(strings.items()))
    for key, entry in cat["strings"].items():
        english = entry.get("localizations", {}).get("en")
        if english is not None:
            changed += _mark_unit(english, key)
            continue
        text = defaults.get(key) or key
        new = READERS.get(key) or vowel(mark(text))
        if new == text:
            continue
        value = {"stringUnit": {"state": "translated", "value": new}}
        rest = list(entry.get("localizations", {}).items())
        at = next((i for i, (code, _) in enumerate(rest) if code > "en"), len(rest))
        entry["localizations"] = dict(rest[:at] + [("en", value)] + rest[at:])
        changed += 1
    return changed


def found_strings(build):
    """The texts a build looks up, each with its `defaultValue` or None: the compiler leaves them in `.stringsdata`
    files under Intermediates.noindex. A text Xcode has not put in the catalog yet would show without its marks."""
    keys = {}
    for path in Path(build).expanduser().rglob("*.stringsdata"):
        # An old Release or archive build left beside the current one still lists texts the app no longer has.
        if any(part.startswith("Release-") or part == "ArchiveIntermediates" for part in path.relative_to(Path(build).expanduser()).parts):
            continue
        tables = json.loads(path.read_text(encoding="utf-8")).get("tables", {})
        keys.update((item["key"], item.get("value")) for item in tables.get("Localizable", []))
    if not keys:
        sys.exit(f"No .stringsdata files under {build}: build the app first")
    return keys


def catalog_pass(write, found={}):
    raw = CATALOG.read_text(encoding="utf-8")
    cat = json.loads(raw)
    if catalog_text(cat) != raw:
        sys.exit("The catalog is not saved the way this script saves it: open and save it once in Xcode's format")
    new = {key: {} for key, text in found.items() if key not in cat["strings"] and vowel(mark(text or key)) != (text or key)}
    if new:
        cat["strings"] = dict(sorted({**cat["strings"], **new}.items()))
    def others():
        return {k: json.dumps({c: v for c, v in e.get("localizations", {}).items() if c != "en"}, ensure_ascii=False)
                for k, e in cat["strings"].items()}
    before = others()
    changed = mark_catalog(cat, found)
    after = others()
    lost = [k for k in before if after.get(k) != before[k]]
    assert not lost, f"a translation changed: {lost[:5]}"
    added = [k for k in after if k not in before]
    assert all(after[k] == "{}" for k in added), "an added key has a translation"
    if write and changed:
        CATALOG.write_text(catalog_text(cat), encoding="utf-8")
    return changed


# --- the Swift sources -----------------------------------------------------------------------------------------

# Screens whose text is an article: it is written in the file in English for every reader (`AppLanguage.article`),
# so its marks are written there too. Everywhere else a string that has a catalog key keeps its plain key.
ARTICLES = ("iPhone/Islam/Beliefs/", "iPhone/Islam/Library/", "iPhone/Islam/Proofs/", "iPhone/Islam/Figures/",
            "iPhone/Islam/Content/Article", "iPhone/Islam/Content/HadithSciencesViews", "iPhone/Islam/Content/IsnadDiagram",
            "iPhone/Islam/Content/ResourceArtwork", "iPhone/Islam/Fiqh/HowToGuides", "iPhone/Islam/Fiqh/SunnahContent",
            "iPhone/Islam/Qiraat/RiwayatDifferencesView")
SKIP_FILES = {"iPhone/Islam/Names/NamesOfAllahFallback.swift",      # --packs writes it with the 99 Names
              "iPhone/Islam/Arabic/ArabicReadingBank.swift",        # --packs writes it from its syllables
              "iPhone/Islam/Library/ProphetFacts.swift",            # generated: build_prophet_facts.py
              "iPhone/Islam/Content/ArticleLengths.swift", "iPhone/Islam/Content/ArticleVisuals.swift"}  # build_islam_corpus.py
# Plain titles that another file's data is looked up by, and the first half of a sentence whose whole is a key.
KEPT = {("iPhone/Islam/Dua/DuaScenes.swift", "After Salaah"), ("iPhone/Islam/Dua/DuaPictures.swift", "After Salaah"),
        # 46:15, the verb "he reached"; the table's balagha is the science, balāghah
        ("iPhone/Islam/Arabic/GrammarCh7SayingMore.swift", "wa-balagha arbaʿīna sanah")} | {
    ("iPhone/Islam/Qiraat/QiraatProfiles.swift", f"Historically {city}. ") for city in ("Kufa", "Kufa and Baghdad", "Basra", "Baghdad")} | {
    # the titles a dua session was saved under before they were respelled (`respelledTitles`): marked, they find nothing
    ("iPhone/Islam/Dua/DuaSessionView.swift", old) for old in (
        "Concerning the athan (the call to prayer)", "Concerning the athaan (the call to prayer)",
        "At the start of the prayer (after takbeer)", "After the last tashahhud and before salam",
        "After the last tashahhud and before salaam", "After salam", "After salaam", "Qunoot Al-Witr",
        "Excellence of Tasbih, Tahmid, Tahlil, and Takbir", "Excellence of TasbeeH, TaHmeed, Tahleel, and Takbeer",
        "After Salah", "After Salaah")}
# Places SwiftUI or the app looks the string up by itself, so a key there stays a key.
LOOKED_UP = re.compile(r"(?:(?:localized|defaultValue):|(?<!\w)(?:Text|Label|Toggle|Picker|Button|Section|TextField|Menu|Link|InterfaceText|"
                       r"navigationTitle|EmptyStateView|accessibilityLabel|accessibilityHint|accessibilityValue|LocalizedStringKey|"
                       r"LocalizedStringResource|NavigationLink|DisclosureGroup|LabeledContent|ProgressView|confirmationDialog|alert)\()\s*$")
LISTS_OF_TERMS = re.compile(r"\b(aliases|keywords|names|spellings|tags|terms|alsoUsed|words|exclude\w*)\s*(?::\s*\[?[\w<>\[\]]*\]?\s*=\s*|:\s*)\[\s*$")
IDENTIFIERS = re.compile(r"\b(id|key|systemName|systemImage|named|url|lessonID|article|forKey|slug|image|icon|symbol|asset|identifier|tag|"
                         r"door|hadith|quran|resource|withExtension|storageKey|defaultsKey|category|kind|style|keywords|aliases|anchor|"
                         r"node|prophet|scrollTo|lesson|chapter|topic|artwork|scene|separator|dateFormat|format|"
                         r"imageName|photo|asset|target|with|of|in)\s*:\s*$")
CODE = re.compile(r"(?:\bImage|\blog\.note|\.focusableImage|\bUIImage\(named:\s*|NSLog|print|fatalError|assertionFailure|precondition\w*|Logger\w*|contains|"
                  r"\btime|hasPrefix|hasSuffix|NSRegularExpression\(pattern:\s*|range\(of:\s*|components\(separatedBy:\s*|Notification\.Name|"
                  r"Selector|forKey:\s*|argument|arguments\w*|URL\(string:\s*|DispatchQueue\(label:\s*|queue\w*)\(?\s*$")
COMPARED = re.compile(r"(?:==|!=|\bcase|~=|firstIndex\(of:|\bindex\(of:)\s*$")
PATTERN = re.compile(r"\\\\?[bsdwBSDW](?![a-z]{2})|\(\?[:i=!<]")     # a regular expression
READING = re.compile(r"\b(reading|readingAlone|readingExample|definiteReading|indefiniteReading|transliteration|translit|latin|said|heard|pronunciation|nameTransliteration)\s*:\s*$")
SHOWN = re.compile(r'(?:\b(?:ArticleChainLink|ArticleStat|ResourceHeroStat|ArticleBranch)\(\s*(?:"[^"\n]*",\s*)?|\btag\(\.\w+,\s*|'
                   r'(?:\.init|\bt)\("[^"]*", "[^"]*",\s*|\b(?:names|note|caption):\s*|\["[A-Z][^"\n]*",\s*|\]\s*,\s*\[\s*)$')
ESCAPE = re.compile(r"\\u\{([0-9A-Fa-f]+)\}")


def _published():
    """Every five words in a row of the two English translations of the Quran that hold a word this file would
    mark. A quotation is the translator's, so those words keep the letters he gave them."""
    import reblock_packs as rb
    pack = rb.Qpk((ROOT / "Resources/Data/Quran/quran.qpk").read_bytes(), "quran")
    grams = set()
    for row in pack.records():
        for text in row[2:4]:
            text = text.decode("utf-8")
            if mark_text(text) != text:
                words = _bare(text)
                grams.update(tuple(words[i:i + 5]) for i in range(len(words) - 4))
    return grams


def _bare(text):
    return [w for w in re.sub(r"[^a-z0-9 ]", "", re.sub(r"\s+", " ", text.lower())).split(" ") if w]


_GRAMS = None


def keep_quotations(old, new):
    """`new`, with every word that stands inside a quoted translation of the Quran put back as it was."""
    global _GRAMS
    if new == old or len(old.split()) < 5:
        return new
    if _GRAMS is None:
        _GRAMS = _published()
    a, b = re.split(r"(\s+)", old), re.split(r"(\s+)", new)
    if len(a) != len(b):
        return new
    at = [i for i in range(0, len(a), 2) if _bare(a[i])]
    words = ["".join(_bare(a[i])) for i in at]
    for n, i in enumerate(at):
        # "Ka‘bah" is this app's older spelling, never a translator's
        if a[i] != b[i] and not re.search(r"\w‘", a[i]) and any(tuple(words[k:k + 5]) in _GRAMS for k in range(max(0, n - 4), n + 1)):
            b[i] = a[i]
    return "".join(b)


def mark_literal(body, fn):
    """A literal's body, marked, with the escapes it was written with kept."""
    escaped = {chr(int(h, 16)): m for m, h in ((m.group(0), m.group(1)) for m in ESCAPE.finditer(body))}
    # "\\n" is a break between two words, not the start of the second
    escaped["\u2028"] = "\\n"
    plain = re.sub(r"(?<!\\)\\n", "\u2028", ESCAPE.sub(lambda m: chr(int(m.group(1), 16)), body))

    def one(text):
        return keep_quotations(text, fn(text))
    new = T._restyle_segments(plain, one)
    if new == plain:
        return body
    return "".join(escaped.get(ch, ch) for ch in new)


def catalog_key(body, multi=False):
    """A literal's body as Xcode keys it: escapes read, interpolations as one mark each, a multi-line literal
    without its indentation. (`transliteration._catalog_key` stops at the second bracket inside a bracket.)"""
    if multi:
        body = body[body.index("\n") + 1:] if "\n" in body else body
        lines = body.split("\n")
        pad = len(lines[-1]) if not lines[-1].strip() else 0
        lines = lines[:-1] if not lines[-1].strip() else lines
        body = "\n".join(l[pad:] if not l[:pad].strip() else l for l in lines)
        body = re.sub(r"\\[ \t]*\n", "", body)
    out, i = [], 0
    while i < len(body):
        if body.startswith("\\(", i):
            k, depth = i + 2, 1
            while k < len(body) and depth:
                if body[k] == '"':
                    k += 1
                    while k < len(body) and body[k] != '"':
                        k += 2 if body[k] == "\\" else 1
                depth += {"(": 1, ")": -1}.get(body[k:k + 1], 0)
                k += 1
            out.append("\x01")
            i = k
        else:
            out.append(body[i])
            i += 1
    text = "".join(out).replace('\\"', '"').replace("\\n", "\n").replace("\\t", "\t").replace("\\\\", "\\")
    return ESCAPE.sub(lambda m: chr(int(m.group(1), 16)), text)


def _catalog_keys():
    keys = json.loads(CATALOG.read_text(encoding="utf-8"))["strings"]
    placeholder = re.compile(r"%(?:\d+\$)?(?:lld|ld|d|@|f|\.\d+f|u|llu|lf)")
    return set(keys) | {placeholder.sub("\x01", k).replace("%%", "%") for k in keys if "%" in k}


def swift_edits(path, rel, keys):
    """(start, end, old, new, compared) for each literal of the file that should carry marks."""
    src = path.read_text(encoding="utf-8")
    article = rel.startswith(ARTICLES)
    for start, end, sort in T.swift_literals(src):
        body = src[start:end]
        if re.fullmatch(r"[ox?2 ]+", body) or (rel, body) in KEPT or \
                body == "lam" and "لَمۡ" in src[max(0, start - 60):start]:
            continue        # a figure's row of ticks and crosses; the word لَمۡ, not the letter
        if "://" in body or not re.search(r"[A-Za-z]", body) or re.fullmatch(r"-[a-z]\w*", body) or \
                re.fullmatch(r"\w+(?:,\w+){2,}|[^\n]+\.(?:csv|json|txt|png|pdf|m4a|mp3)", body) or PATTERN.search(body):
            continue        # an argument, a table's header, a file's name, what a search looks for
        before = src[max(0, start - 90):start].rstrip('#"')
        reading = READING.search(before) or (re.search(r"case \.\w+: return \"?$", before) and
                                             rel.endswith(("GrammarLessonModel.swift", "GrammarSignFigures.swift")))
        if re.fullmatch(r"[a-z0-9_\-]+:?", body) and not reading or \
                re.fullmatch(r"(?:Miracle|Prophecy|ProphetMiracle)-[a-z0-9\-]+|[A-Za-z]+\d+", body):
            continue        # an id
        if IDENTIFIERS.search(before) or CODE.search(before) or LISTS_OF_TERMS.search(before):
            continue
        tail = src[max(0, start - 900):start]
        left, right = tail.rfind("["), tail.rfind("]")
        inside = re.sub(r'"(?:[^"\\\n]|\\.)*"', "", tail[left + 1:]) if left > right else ""
        if left > right and inside.count("(") <= inside.count(")") and LISTS_OF_TERMS.search(tail[:left + 1]):
            continue        # one of the words themselves, not a word inside `Term(reading: "...")`
        listed = left > right or before.rstrip().endswith((",", "["))
        reading = reading or left > right and re.search(r"\bwrong: ?\[$", tail[:left + 1])   # misreadings, spelled
        if listed and not any(c.isupper() for c in body) and len(body.split()) <= 6 and not reading and not SHOWN.search(before) and \
                not (" " in body and "/Figures/" in rel):
            continue        # a short lower-case word in a list is something to match, not something to read
        if catalog_key(body, sort == "multi") in keys and (
                not article and not reading or LOOKED_UP.search(before) or
                src[end:end + 24].lstrip('"#').startswith(".localizedDisplay")):
            continue
        new = READERS[body] if body in READERS and not re.search(r"\b(?:label|transliteration|english)\s*:\s*$", before) \
            else mark_literal(body, mark_label if reading else mark)
        if new != body:
            after = src[end:end + 6].lstrip('"#')
            compared = bool(COMPARED.search(before)) or after.startswith((":", " ==", " !=", "]")) and not listed \
                or bool(re.search(r'\bcase "[^\n]*$', before))
            if compared and not any(c.isupper() for c in body) and len(body.split()) <= 3:
                continue    # an id, or a letter's own key
            yield start, end, body, new, compared


def source_pass(write, report=None):
    keys = _catalog_keys()
    found = {}
    for path in sorted((ROOT / "iPhone/Islam").rglob("*.swift")):
        rel = str(path.relative_to(ROOT))
        if rel not in SKIP_FILES:
            found[path] = list(swift_edits(path, rel, keys))
    written = {old for edits in found.values() for _, _, old, _, compared in edits if not compared}
    count = 0
    for path, edits in found.items():
        # what a comparison looks for changes only when the text it is compared with does
        kept = [e for e in edits if not e[4] or e[2] in written]
        if report is not None:
            report += [(str(path.relative_to(ROOT)), e, e in kept) for e in edits]
        count += len(kept)
        if write and kept:
            src = path.read_text(encoding="utf-8")
            for start, end, _, new, _ in reversed(kept):
                src = src[:start] + new + src[end:]
            path.write_text(src, encoding="utf-8")
    return count


# --- the command line ------------------------------------------------------------------------------------------

# a parameter that puts Arabic on the screen, and not a word to compare
SHOWN_ARABIC = re.compile(r"\b(arabic\w*|title|label|text|caption|heading|header|name\w*|value|detail|note|subtitle|Text\(|Text\(verbatim)[:(]?\s*$")
# the mushaf's own marks: a word with one is written as the Quran writes it
MUSHAF_MARK = re.compile("[\u0610-\u061a\u0652-\u065f\u0670\u06d6-\u06ed]")


def unmarked_arabic():
    """(place, word, the text it stands in) for each Arabic word a reader sees without one mark, outside the
    words `leftBare` of arabic_marks.json lists (roots, letter shapes, and what a lookup compares)."""
    import arabic_marks as AR
    left = set(AR.DATA.get("leftBare", "").split())

    def words(text):
        text = ESCAPE.sub(lambda m: chr(int(m.group(1), 16)), text)
        return [w for w in AR.WORD.findall(text) if len(AR.bare(w)) > 2 and AR.bare(w) == w.replace("\u0640", "")
                and not MUSHAF_MARK.search(w) and w not in left]

    for key, entry in json.loads(CATALOG.read_text(encoding="utf-8"))["strings"].items():
        shown = entry.get("localizations", {}).get("en", {}).get("stringUnit", {}).get("value", key)
        for word in words(shown):
            yield "catalog", word, key
    keys = _catalog_keys()
    for path in sorted((ROOT / "iPhone").rglob("*.swift")):
        if path.name in ("ArabicReadingBank.swift", "MasjidView.swift", "AskAIIntent.swift"):
            continue        # words to read without marks, places' own names, what a question may say
        src = path.read_text(encoding="utf-8")
        for start, end, sort in T.swift_literals(src):
            body = src[start:end]
            if PATTERN.search(body):
                continue
            # a key shows its value, read above; and a list of what someone may type is not shown
            if catalog_key(body, sort == "multi") in keys or not (re.search("[A-Za-z]{3}", body) or SHOWN_ARABIC.search(src[max(0, start - 60):start])):
                continue
            before = src[max(0, start - 90):start].rstrip('#"')
            tail = src[max(0, start - 900):start]
            left_bracket, right_bracket = tail.rfind("["), tail.rfind("]")
            if IDENTIFIERS.search(before) or CODE.search(before) or COMPARED.search(before) or LISTS_OF_TERMS.search(before) or \
                    left_bracket > right_bracket and LISTS_OF_TERMS.search(tail[:left_bracket + 1]):
                continue
            for word in words(src[start:end]):
                yield f"{path.relative_to(ROOT)}:{src.count(chr(10), 0, start) + 1}", word, src[start:end]


def check(packs=True):
    """How many places are still written the old way, each printed."""
    found, report = 0, []
    source_pass(False, report)
    for rel, (_, _, old, new, _), kept in report:
        if kept:
            found += 1
            print(f"{rel}: {old[:80]!r} should be {new[:80]!r}")
    strings = json.loads(CATALOG.read_text(encoding="utf-8"))
    was = {k: json.dumps(e.get("localizations", {}).get("en"), ensure_ascii=False) for k, e in strings["strings"].items()}
    mark_catalog(strings)
    for key, entry in strings["strings"].items():
        now = json.dumps(entry.get("localizations", {}).get("en"), ensure_ascii=False)
        if now != was.get(key):
            found += 1
            print(f"catalog: {key[:100]!r} has no marked English value")
    for place, word, text in unmarked_arabic():
        found += 1
        print(f"{place}: {word} has no marks in {text[:80]!r}")
    if packs:
        import transliteration_packs
        for step in transliteration_packs.all_steps(False):
            if step.changes:
                found += len(step.changes)
                print(f"{step.path.relative_to(ROOT)}: {len(step.changes)} texts, the first {step.changes[0][0]!r:.90}")
    return found


def guesses():
    """The words of the catalog whose marks were guessed from their own letters, where the guess can be wrong: a
    capital H, S, T, D or Z that opens a word may only be a capital ("Haatim" is Ḥātim, "Haaroon" is Hārūn), and a ’
    may stand for the ʿayn ("fa’lala" is faʿlala). One that is wrong gets its line in "words"."""
    global log
    log = {"mech": collections.Counter(), "mechm": {}, "conv": collections.Counter(), "ex": {}}
    mark.cache_clear()
    where = {}
    for key in json.loads(CATALOG.read_text(encoding="utf-8"))["strings"]:
        before = set(log["mechm"])
        mark(key)
        where.update({word: key for word in set(log["mechm"]) - before})
    for word, marked in sorted(log["mechm"].items()):
        if word[0] in "HSTDZ" and not word.isupper() or "ʾ" in marked:
            at = where[word].find(word)
            print(f"{word} -> {marked} | {where[word][max(0, at - 40):at + len(word) + 25]!r}")
    log = None
    mark.cache_clear()


def main(arguments):
    known = {"--check", "--check-text", "--source", "--catalog", "--packs", "--guesses"}
    build = next((a for a in arguments if not a.startswith("--")), None)
    arguments = [a for a in arguments if a != build]
    if not arguments or set(arguments) - known:
        sys.exit(__doc__)
    if "--source" in arguments:
        print("articles:", source_pass(True), "texts marked")
    if "--catalog" in arguments:
        print("catalog:", catalog_pass(True, found_strings(build) if build else {}), "English values written")
    if "--packs" in arguments:
        import transliteration_packs
        print("packs:", sum(len(step.changes) for step in transliteration_packs.all_steps(True)), "texts marked")
    if "--guesses" in arguments:
        guesses()
    if "--check" in arguments or "--check-text" in arguments:
        found = check(packs="--check" in arguments)
        print(f"{found} left" if found else "Nothing left to mark")
        return 1 if found else 0
    return 0


if __name__ == "__main__":
    sys.path.insert(0, str(ROOT / "Scripts"))
    import transliteration_marks        # the packs' script imports this file by name: one copy of its tables
    raise SystemExit(transliteration_marks.main(sys.argv[1:]))
