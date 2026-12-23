import os,sys,json
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from lib import *
done={t["id"] for f in glob.glob(str(W/"src/Scripts/theme_atlas/sentences/*.json")) for t in json.load(open(f))}
def grade(r):
    try:
        f=L.passage(r); g=getattr(f[1],"grades",None) or getattr(f[1],"grade",None); return f" (grade: {g})" if g and f[0]!="verse" else ""
    except Exception: return ""
todo=[t for t in T.values() if t["id"] not in done]
blocks=[]
for t in todo:
    b=f"\n\n# THEME {t['id']}: {t['title']}\nCovers: {t['scope']}\nAsked as: {'; '.join(t['aliases'][:22])}\n"
    for i,x in enumerate(t["facets"]):
        b+=f"\n## SECTION {i}: {x['label']}\n"+"".join(f"- [{r}]{grade(r)} {text(r)}\n" for r in x["key"])
    blocks.append((t["file"],t["id"],b,len(t["facets"])))
N=int(sys.argv[1]); total=sum(len(b)+n*700 for _,_,b,n in blocks); target=total/N
cur=[];size=0;out=[]
for x in blocks:
    w=len(x[2])+x[3]*700
    if cur and size+w/2>target and len(out)<N-1: out.append(cur);cur=[];size=0
    cur.append(x); size+=w
out.append(cur)
for i,c in enumerate(out,1):
    (H/f"in-{i}.md").write_text("".join(x[2] for x in c)); print(i,len(c),"themes",sum(x[3] for x in c),"sections",sum(len(x[2]) for x in c)//1024,"KB",sorted({x[0] for x in c}))
print(len(todo),"themes")
