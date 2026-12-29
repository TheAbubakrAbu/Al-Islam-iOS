import math, re, numpy as np
from PIL import Image, ImageFilter
from scipy import ndimage as nd
from glyphs import place
from shot import shot
AR="Rakkas-Regular.ttf"; EN="Nunito[wght].ttf"
CREAM="#FFF9EC"
def f(v): return f"{v:.1f}"
def lin(id,stops,x1=0,y1=0,x2=0,y2=1): return f'<linearGradient id="{id}" x1="{x1}" y1="{y1}" x2="{x2}" y2="{y2}">'+"".join(f'<stop offset="{o}" stop-color="{c}"'+(f' stop-opacity="{a[0]}"' if a else "")+'/>' for o,c,*a in stops)+'</linearGradient>'
def rad(id,cx,cy,r,stops): return f'<radialGradient id="{id}" gradientUnits="userSpaceOnUse" cx="{cx}" cy="{cy}" r="{r}">'+"".join(f'<stop offset="{o}" stop-color="{c}"'+(f' stop-opacity="{a[0]}"' if a else "")+'/>' for o,c,*a in stops)+'</radialGradient>'
def P(d,fill,extra=""): return f'<path d="{d}" fill="{fill}" {extra}/>'
def C(x,y,r,fill,extra=""): return f'<circle cx="{f(x)}" cy="{f(y)}" r="{f(r)}" fill="{fill}" {extra}/>'
def arch(cx,w,top,bottom,spring,r=0):
    h=spring-top; a,b=cx-w/2,cx+w/2
    foot=f"V{f(bottom)}H{f(a)}Z" if not r else f"V{f(bottom-r)}Q{f(b)},{f(bottom)} {f(b-r)},{f(bottom)}H{f(a+r)}Q{f(a)},{f(bottom)} {f(a)},{f(bottom-r)}Z"
    return f"M{f(a)},{f(spring)}C{f(a)},{f(spring-h*0.62)} {f(cx-w*0.17)},{f(top+h*0.20)} {f(cx)},{f(top)}C{f(cx+w*0.17)},{f(top+h*0.20)} {f(b)},{f(spring-h*0.62)} {f(b)},{f(spring)}"+foot
def petals(cx,cy,R,n,depth,rot=0):
    """A round flower or sun: n round lobes on a circle."""
    d="";p=[(cx+R*math.cos(rot+2*math.pi*i/n),cy+R*math.sin(rot+2*math.pi*i/n)) for i in range(n)]
    half=math.dist(p[0],p[1])/2; r=half*depth
    for i,(x,y) in enumerate(p+p[:1]): d+=(f"M{f(x)},{f(y)}" if i==0 else f"A{f(r)},{f(r)} 0 0 1 {f(x)},{f(y)}")
    return d+"Z"
def star8(cx,cy,R,inner=None,rot=math.pi/8*0):
    inner=inner or R*0.765; pts=[]
    for i in range(16):
        q=R if i%2==0 else inner; a=rot+math.pi/8*i-math.pi/2; pts.append((cx+q*math.cos(a),cy+q*math.sin(a)))
    return "M"+"L".join(f"{f(x)},{f(y)}" for x,y in pts)+"Z"
def spark(x,y,r,fill,extra=""):
    k=r*0.16; return P(f"M{f(x)},{f(y-r)}Q{f(x+k)},{f(y-k)} {f(x+r)},{f(y)}Q{f(x+k)},{f(y+k)} {f(x)},{f(y+r)}Q{f(x-k)},{f(y+k)} {f(x-r)},{f(y)}Q{f(x-k)},{f(y-k)} {f(x)},{f(y-r)}Z",fill,extra)
def star5(x,y,r,fill,rot=0):
    pts=[]
    for i in range(10):
        q=r if i%2==0 else r*0.45; a=rot-math.pi/2+math.pi/5*i; pts.append(f"{f(x+q*math.cos(a))},{f(y+q*math.sin(a))}")
    return f'<path d="M{"L".join(pts)}Z" fill="{fill}" stroke="{fill}" stroke-width="{f(r*0.18)}" stroke-linejoin="round"/>'
def moon(cx,cy,R,fill,ox=0.36,oy=-0.18,r=0.80,extra=""):
    """A crescent: the disc less a smaller one pushed toward (ox, oy)."""
    ax,ay,b=cx+ox*R,cy+oy*R,r*R; d=math.hypot(ax-cx,ay-cy); a=(R*R-b*b+d*d)/(2*d); h=math.sqrt(R*R-a*a); ux,uy=(ax-cx)/d,(ay-cy)/d
    p=(cx+a*ux-h*uy,cy+a*uy+h*ux); q=(cx+a*ux+h*uy,cy+a*uy-h*ux)
    return P(f"M{f(p[0])},{f(p[1])}A{f(R)},{f(R)} 0 1 1 {f(q[0])},{f(q[1])}A{f(b)},{f(b)} 0 {1 if a<d else 0} 0 {f(p[0])},{f(p[1])}Z",fill,extra)
def ar(s,cx,cy,w=None,h=None,fill=CREAM,extra=""): return place(AR,s,cx,cy,w=w,h=h,attr=f'fill="{fill}" {extra}')[0]
def en(s,cx,cy,size=60,fill=CREAM,w=None,wght=800,track=6): 
    return place(EN,s,cx,cy,size=None if w else size,w=w,wght=wght,track=track,anchor="mo",attr=f'fill="{fill}"')[0]
def art(name,x,y,s,uid):
    """A drawing from the icons, its ids made its own."""
    t=open(f"art/{name}.svg").read(); t=t[t.index(">",t.index("<svg"))+1:t.rindex("</svg>")]
    for i in set(re.findall(r'id="([^"]+)"',t)): t=t.replace(f'id="{i}"',f'id="{uid}{i}"').replace(f"url(#{i})",f"url(#{uid}{i})").replace(f'href="#{i}"',f'href="#{uid}{i}"')
    return f'<g transform="translate({x} {y}) scale({s})">{t}</g>'
def finish(name,body,defs="",border=26,close=26,shadow=True,size=618,margin=11):
    """Render, cut a cream border round the outside, fit the whole to 618, add a soft shadow."""
    N,PAD,K=1000,90,1.5; M=N+2*PAD
    shot(f'<svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" width="{M}" height="{M}" viewBox="{-PAD} {-PAD} {M} {M}"><defs>{defs}</defs>{body}</svg>',f"out/{name}-raw.png",M,M,K)
    im=np.asarray(Image.open(f"out/{name}-raw.png").convert("RGBA")).astype(np.float32)/255; a=im[...,3]; m=a>0.5
    edt=nd.distance_transform_edt
    big=edt(~m)<=(border+close)*K; big=nd.binary_fill_holes(edt(big)>close*K)      # closing: gaps narrower than 2*close fill in
    big=np.maximum(nd.gaussian_filter(big.astype(np.float32),1.1),0)
    edge=np.clip((big-0.5)*2.6+0.5,0,1); cream=np.array([1.0,0.976,0.925],np.float32)
    pm=np.dstack([(cream*(1-a[...,None])+im[...,:3]*a[...,None])*edge[...,None],edge])
    ys,xs=np.where(edge>0.5); x0,x1,y0,y1=xs.min(),xs.max()+1,ys.min(),ys.max()+1; s=max(x1-x0,y1-y0); k=(size-2*margin)/s
    src=Image.fromarray(np.clip(pm*255+0.5,0,255).astype("uint8"),"RGBa").crop((x0,y0,x1,y1)); w,h=round((x1-x0)*k),round((y1-y0)*k); src=src.resize((w,h),Image.LANCZOS)
    out=Image.new("RGBa",(size,size)); out.paste(src,((size-w)//2,(size-h)//2-(1 if shadow else 0))); q=np.asarray(out).astype(np.float32)/255
    if shadow:
        sh=nd.gaussian_filter(np.roll(q[...,3],3,axis=0),3.6)*0.34; q=np.dstack([q[...,:3],q[...,3]+sh*(1-q[...,3])])
    Image.fromarray(np.clip(q*255+0.5,0,255).astype("uint8"),"RGBa").convert("RGBA").save(f"out/{name}.png",optimize=True)
    return name,(w,h),round(k*K*1.0,3)
