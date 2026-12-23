"""grades.py out-N.json ...: one rule for naming a narration's weakness. Where two or more of the graders the app lists call it
weak and the sentence rests on nothing stronger, the sentence says so; where one does, it does not."""
import json,re,sys
from lib import *
def g(r):
    f=L.passage(r)
    if f[0]=='verse': return None
    s=str(getattr(f[1],"grades",None) or getattr(f[1],"grade",None) or '')
    rows=[x.split('\x1f') for x in s.split('\x1e') if '\x1f' in x]
    weak=[a for a,b in rows if re.search(r"da.?if|weak|munkar|mawdu",b,re.I)]
    return len(weak),len(rows)
NAMES=re.compile(r'\bweak\b(?!,? (one|and poor))|\bgraded\b')
SAYS=re.compile(r'narrations?[^.;]{0,40}\b(graded?|weak)|grade[sd]? [^.;]{0,30}weak|graded (it|both)',re.I)
over=under=0
for p in sys.argv[1:]:
    for t in json.load(open(p)):
        for lab,ls in [('OPENING',t['opening'])]+[(s['label'],s['say']) for s in t['sections']]:
            whole=' '.join(l['t'] for l in ls)
            for l in ls:
                gs={r:g(r) for r in l['refs']}; rated={r:x for r,x in gs.items() if x}
                verses=[r for r,x in gs.items() if x is None]
                worst=max((x[0] for x in rated.values()),default=0)
                says=bool(SAYS.search(l['t']))
                if says and worst<2: over+=1; print('NAMED, ONE OR NONE WEAK',p[4:-5],t['id'],'/',lab,'|',l['t'],rated)
                bad=[r for r,x in rated.items() if x[0]>=2]
                if bad and not says and not SAYS.search(whole): under+=1; print('NOT NAMED',p[4:-5],t['id'],'/',lab,'|',l['t'],{r:rated.get(r,'sahihayn or verse') for r in l['refs']})
print('over',over,'under',under)
