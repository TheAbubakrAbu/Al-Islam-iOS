import json,glob,sys,re
from pathlib import Path
H=Path(__file__).resolve().parent; W=H.parent.parent; sys.path.insert(0,str(W/"src/Scripts"))
import askai_packs as P, askai_atlas as A
L=P.Library()
FILES=sorted(glob.glob(str(W/"src/Scripts/theme_atlas/*.json")))
T={t["id"]:dict(t,file=Path(f).name) for f in FILES for t in json.load(open(f))}
def text(r):
    f=L.passage(r); return " ".join((L.verses[r]["saheeh"] if f[0]=="verse" else (f[1].narrator or "")+" "+(f[1].english or "")).split())
SCHOLARS=re.compile(r"^(Scholars|The four schools)\b")
