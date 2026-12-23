"""check.py <out-N.json> ...: shape, exact quotations, lengths, numbers, forbidden marks."""
import sys,json,re,os
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from lib import *
bad=0
def say(*a):
    global bad; bad+=1; print(*a)
for p in sys.argv[1:]:
    D=json.load(open(p)); m=re.search(r"out-(\d+)",p)
    if m:
        want=re.findall(r"^# THEME (\S+):",(H/f"in-{m[1]}.md").read_text(),re.M)
        if [t["id"] for t in D]!=want: say("themes missing or out of order:",sorted(set(want)-{t["id"] for t in D})[:9])
    for t in D:
        if t["id"] not in T: say("no theme",t["id"]); continue
        F=T[t["id"]]["facets"]; w=t["id"]
        if len(F)!=len(t["sections"]): say(w,"has",len(F),"sections, you wrote",len(t["sections"])); continue
        parts=[("OPENING",t["opening"],{r for x in F for r in x["key"]},8,48)]
        for x,y in zip(F,t["sections"]):
            v=f"{w} / {x['label']}:"
            if A.unmarked(x["label"])!=A.unmarked(y["label"]): say(v,"label differs:",y["label"])
            parts.append((x["label"],y["say"],set(x["key"]),10,64))
            for r in x["key"]:
                q=y["words"].get(r)
                if not q: say(v,"no words for",r); continue
                if " ".join(q.split()) not in text(r): say(v,"not an exact run of",r,":",q[:80])
                if not 3<=len(q.split())<=36 and " ".join(q.split())!=text(r): say(v,r,"words are",len(q.split()),"long")
            for r in y["words"]:
                if r not in x["key"]: say(v,"words for a passage not here:",r)
        for label,lines,ok,least,most in parts:
            v=f"{w} / {label}:"; n=sum(len(l["t"].split()) for l in lines)
            if not least<=n<=most: say(v,n,"words")
            if not any(l["refs"] for l in lines): say(v,"no sentence has a passage")
            if re.match(r"(Yes|No)\b[:,.]",lines[0]["t"]): say(v,"opens with a yes or a no, but the reader sees it under a heading, not after a question:",lines[0]["t"][:60])
            for l in lines:
                s=l["t"]
                if not l["refs"] and not SCHOLARS.search(s): say(v,"no passage, and not a scholars' sentence:",s[:70])
                if l["refs"] and SCHOLARS.search(s): say(v,"a scholars' sentence carries no number:",s[:70])
                if len(l["refs"])>5: say(v,"more than five passages:",s[:60])
                for r in l["refs"]:
                    if r not in ok: say(v,"not a passage here:",r)
                if re.search("\u2014| - |!|\u2013 ",s): say(v,"dash or exclamation mark:",s[:70])
                if re.search(r"\bconsensus\b|\bThis section\b|\bThese passages\b|\ball scholars\b|unanimous",s,re.I): say(v,"forbidden phrase:",s[:70])
                if re.search("[āīūḥṣḍṭẓʿʾ]",s): say(v,"spell it plainly:",s[:70])
                if not re.search(r"[.\")”]$",s): say(v,"unfinished:",s[-40:])
print("problems:",bad)
