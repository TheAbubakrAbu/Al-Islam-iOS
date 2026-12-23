"""side.py N ...: side-N.md, each written sentence beside its passages, for the checkers."""
import sys,json,os
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from lib import *
def line(l): return f"- {l['t']}  {l['refs'] if l['refs'] else '[no number: scholars]'}"
for n in sys.argv[1:]:
    out=[]
    for t in json.load(open(H/f"out-{n}.json")):
        a=T[t["id"]]; out.append(f"\n\n# THEME {t['id']}: {a['title']}\nCovers: {a['scope']}\n\n**OPENING**\n"+"\n".join(line(l) for l in t["opening"]))
        for x,y in zip(a["facets"],t["sections"]):
            out.append(f"\n## {x['label']}\n**SAYS**\n"+"\n".join(line(l) for l in y["say"])+"\n**SHOWN WORDS**\n"+"\n".join(f"  {r}: \u201c{y['words'].get(r)}\u201d" for r in x["key"])
                       +"\n**PASSAGES**\n"+"\n".join(f"- [{r}] {text(r)}" for r in x["key"]))
    (H/f"side-{n}.md").write_text("\n".join(out)); print(n,len("\n".join(out)))
