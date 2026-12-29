import stickers as set1, re, numpy as np, io
from kit import *
from glyphs import place as pl
from shot import shot
import json
calls=[]
def rec(name,s,cx,cy,**k):
    r=pl(name,s,cx,cy,**k); calls.append((cur,s,r[0],r[1])); return r
import kit; set1.place=rec; kit.place=rec
for cur in ("salam","alhamdulillah","mashaallah","inshaallah","jazakallah","ameen","ramadan","eid","hajj","palestine"):
    n0=len(calls); set1.S[cur](); last={}
    for c in calls[n0:]: last[c[1]]=c                     # block() lays out twice: keep the final placing
    it=list(last.values()); rows=[]
    for i,c in enumerate(it):
        shot(f'<svg xmlns="http://www.w3.org/2000/svg" width="1000" height="1000">{c[2]}</svg>',"out/t.png",1000,1000); rows.append(np.asarray(Image.open("out/t.png").convert("RGBA"))[...,3]>100)
    for i in range(len(it)-1):
        d=nd.distance_transform_edt(~rows[i])[rows[i+1]].min(); print(f"{cur:14} {it[i][1]:>12} / {it[i+1][1]:<18} closest ink {d:5.1f}",("  <-- TOUCHES" if d<8 else ""))
