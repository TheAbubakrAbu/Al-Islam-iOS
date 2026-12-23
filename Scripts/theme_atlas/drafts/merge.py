"""merge.py: every out-N.json into src/Scripts/theme_atlas/sentences/<theme file>.json, in each file's own order.
Only batches named in CHECKED go in. first42.json holds the themes written and checked before this round."""
import json,glob,sys,os
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from lib import *
CHECKED=[1,2,3,4,5,6,7,8,9,10,11,12,13,15,16,17]  # written AND fact-checked by someone else; the other out-N.json are drafts and stay out
S=W/"src/Scripts/theme_atlas/sentences"
KEEP=json.load(open(H/"first42.json"))
have={t["id"]:t for t in KEEP}
new={t["id"]:t for p in [H/f"out-{n}.json" for n in CHECKED] for t in json.load(open(p))}
have.update(new); written=0
for f in FILES:
    rows=[have[t["id"]] for t in json.load(open(f)) if t["id"] in have]
    if rows: (S/Path(f).name).write_text(json.dumps(rows,ensure_ascii=False,indent=1)+"\n",encoding="utf-8"); written+=len(rows)
print("themes with sentences:",written,"of",len(T),"| from this round:",len(new),"| still missing:",len(set(T)-set(have)))
