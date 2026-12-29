# The sixteen drawn stickers of the Al-Islam pack. Run `python3 stickers.py` here (or with names): pictures land in out/, a contact sheet in sheet.png.
# Needs numpy, scipy, Pillow, fontTools, uharfbuzz and Playwright's Chromium. Then `python3 touch.py` measures the gap between the lines.
import os; os.makedirs("out",exist_ok=True)
import sys
from kit import *
from concurrent.futures import ProcessPoolExecutor
S={}
def block(lines,english,cx,cy,gap,eg,fill,colors={},efill=None,elead=62):
    """Arabic lines then English lines, set by their own ink and centred as one on cy. A gap may be negative: then the ink itself is checked."""
    def run(y):
        o="";boxes=[]
        for i,(t,w) in enumerate(lines):
            p,b=place(AR,t,cx,y,w=w,anchor="mt",attr=f'fill="{colors.get(i,fill)}"'); o+=p; boxes.append(b); y=b[3]+(gap[i] if isinstance(gap,(list,tuple)) and i<len(gap) else gap if not isinstance(gap,(list,tuple)) else 0)
        y=boxes[-1][3]+eg
        for i,(t,w) in enumerate(english):
            p,b=place(EN,t,cx,y if i==0 else y+elead*i,w=w,wght=800,track=3,anchor="mt",attr=f'fill="{efill or fill}"'); o+=p; boxes.append(b)
        return o,boxes
    _,b=run(0); H=max(x[3] for x in b); return run(cy-H/2)[0]
def stack(lines,cx,top,gap,fill,colors={}):
    """Arabic lines, each by its own ink: the next begins gap below the last one's lowest point."""
    o="";y=top
    for i,(t,w) in enumerate(lines):
        p,b=place(AR,t,cx,y,w=w,anchor="mt",attr=f'fill="{colors.get(i,fill)}"'); o+=p; y=b[3]+gap
    return o,y-gap
def sticker(fn): S[fn.__name__.replace("_","-")]=fn; return fn

@sticker
def salam():                                        # the greeting at the door
    d=lin("a",[(0,"#0B4A2C"),(0.75,"#14703F"),(1,"#1B8049")])+rad("g",500,1010,560,[(0,"#FFE08A",0.95),(0.22,"#E8C55A",0.55),(0.6,"#4FA552",0.25),(1,"#0F5A35",0)])+lin("fr",[(0,"#F8D77A"),(1,"#D99A25")])
    i=arch(500,716,92,920,410,8)
    b=P(arch(500,800,40,960,404,28),"url(#fr)")+P(i,"url(#a)")+P(i,"url(#g)")+P(arch(500,668,130,896,414,4),"none",'stroke="#F8D77A" stroke-width="5" stroke-opacity="0.75"')
    b+=P(star8(500,208,32),"#F8D77A")+P(star8(500,208,16),"#0F5A35")
    b+=block([("السلام",440),("عليكم",400)],[("Assalamu Alaikum",500)],500,556,-52,10,CREAM)
    return d,b

@sticker
def alhamdulillah():                                # a sun
    d=rad("o",500,500,470,[(0,"#FFC24A"),(0.72,"#FF9F2E"),(1,"#F07C1E")])+rad("i",500,640,470,[(0,"#FFF1C4"),(0.45,"#FFDB7D"),(1,"#FFC350")])
    b=P(petals(500,500,410,16,1.02),"url(#o)")+C(500,500,362,"url(#i)")+C(500,500,340,"none",'stroke="#E8871F" stroke-width="5" stroke-opacity="0.55"')
    ink="#17452B"; b+=block([("الحمد",390),("لله",235)],[("Alhamdulillah",400)],500,492,4,44,ink)
    return d,b

@sticker
def mashaallah():                                   # the eight-point star
    d=lin("t",[(0,"#1C8C96"),(1,"#0B4F63")])+rad("g",500,760,560,[(0,"#8FE3D2",0.55),(0.6,"#2FA3A3",0.15),(1,"#0B4F63",0)])
    s=star8(500,500,458); 
    b=P(s,"url(#t)",'stroke="#0F6472" stroke-width="22" stroke-linejoin="round"')+P(s,"url(#g)")+P(star8(500,500,404),"none",'stroke="#F6CF6B" stroke-width="7" stroke-linejoin="round"')
    for k in range(8):
        a=math.pi/4*k-math.pi/2; b+=C(500+436*math.cos(a),500+436*math.sin(a),8,"#F6CF6B")
    b+=block([("ما شاء",430),("الله",250)],[("MashaAllah",340)],500,500,4,36,CREAM,{1:"#FBD978"})
    return d,b

@sticker
def inshaallah():                                   # tomorrow: a sky about to turn to morning
    d=lin("s",[(0,"#152B5C"),(0.42,"#35488F"),(0.70,"#B9647F"),(0.86,"#F59A4B"),(1,"#FFC65C")])+'<clipPath id="c"><circle cx="500" cy="500" r="440"/></clipPath>'+rad("g",500,905,420,[(0,"#FFF0B8",1),(0.35,"#FFD77A",0.6),(1,"#FFB04A",0)])
    b=C(500,500,440,"url(#s)")+f'<g clip-path="url(#c)">{C(500,905,300,"url(#g)")}{C(500,902,84,"#FFF3CC")}'
    b+=P("M0,872C120,820 210,838 320,862C420,884 560,890 690,858C800,830 890,828 1000,868V1000H0Z","#3A2A55")+P("M0,915C160,880 300,900 460,918C640,936 820,900 1000,908V1000H0Z","#241C40")+'</g>'
    b+=moon(640,176,62,"#FFE9A8",ox=0.42,oy=-0.22,r=0.82)
    for x,y,r in ((330,190,15),(455,128,10),(242,300,11),(770,262,10),(806,350,13),(545,225,8)): b+=spark(x,y,r*1.7,"#FFF3CC")
    b+=block([("إن شاء",430),("الله",250)],[("InshaAllah",330)],500,512,-34,34,CREAM)
    return d,b

@sticker
def jazakallah():                                   # a flower, handed over
    d=rad("p",500,500,470,[(0,"#F58CA3"),(0.7,"#E8607F"),(1,"#CC3F63")])+rad("i",500,640,440,[(0,"#FFF6EA"),(0.6,"#FFE7DA"),(1,"#FFD4CB")])
    b=P(petals(500,500,372,8,1.05,math.pi/8),"url(#p)")
    for k in range(8):
        a=math.pi/4*k+math.pi/8; b+=f'<path d="M{f(500+300*math.cos(a))},{f(500+300*math.sin(a))}L{f(500+360*math.cos(a))},{f(500+360*math.sin(a))}" stroke="#B5305A" stroke-opacity="0.35" stroke-width="8" stroke-linecap="round"/>'
    b+=C(500,500,338,"url(#i)")+C(500,500,316,"none",'stroke="#E8607F" stroke-width="5" stroke-opacity="0.5"'); ink="#8E1F45"
    b+=block([("جزاك الله",520),("خيرًا",250)],[("JazakAllahu",300),("Khayran",200)],500,500,16,34,ink,elead=62)
    return d,b

@sticker
def ameen():                                        # thirty-three beads
    d=rad("d",500,400,430,[(0,"#23936A"),(0.7,"#127052"),(1,"#0B5340")])+'<radialGradient id="bd" cx="0.36" cy="0.32" r="0.75"><stop offset="0" stop-color="#FFE2A0"/><stop offset="0.45" stop-color="#EDA53A"/><stop offset="1" stop-color="#A85F14"/></radialGradient>'+lin("ts",[(0,"#EDA53A"),(1,"#B96C18")])
    cx,cy,R,n=500,428,366,33; b=C(cx,cy,R-8,"url(#d)")+C(cx,cy,R-58,"none",'stroke="#F6CF6B" stroke-width="5" stroke-opacity="0.6"')
    for k in range(n+1):
        a=math.pi/2+2*math.pi*k/(n+1); x,y=cx+R*math.cos(a),cy+R*math.sin(a)
        if k==0: continue
        b+=C(x,y,33.2 if k%11 else 33.2,"url(#bd)")
    b+=f'<rect x="474" y="764" width="52" height="86" rx="24" fill="url(#bd)"/>'+C(500,866,21,"url(#bd)")+P("M482,880H518L540,966Q500,980 460,966Z","url(#ts)")+"".join(f'<path d="M{500+(x*0.55)},888L{500+x},966" stroke="#8A4C0E" stroke-opacity="0.5" stroke-width="4"/>' for x in (-22,-8,8,22))
    b+=ar("آمين",500,392,w=490)+en("Ameen",500,640,w=236,track=3)
    return d,b

@sticker
def ramadan():                                      # the words are the light in the lantern
    d=lin("m",[(0,"#35579F"),(1,"#152A5B")])+lin("dm",[(0,"#1B3370"),(0.35,"#3F64B0"),(1,"#152A5B")],0,0,1,0)+rad("g",500,640,470,[(0,"#FFF6D2"),(0.45,"#FFDF86"),(1,"#F9A53A")])+lin("go",[(0,"#FBDD87"),(1,"#D8962A")])
    b='<circle cx="500" cy="74" r="36" fill="none" stroke="url(#go)" stroke-width="18"/><rect x="462" y="112" width="76" height="32" rx="10" fill="url(#go)"/>'
    b+=P("M500,132C574,172 742,196 772,296H228C258,196 426,172 500,132Z","url(#dm)")
    for k in (0.36,0.72): b+="".join(f'<path d="M500,138C{f(500+q*k*60)},178 {f(500+q*k*250)},206 {f(500+q*k*268)},296" fill="none" stroke="#FBDD87" stroke-opacity="0.55" stroke-width="5"/>' for q in (-1,1))
    b+='<rect x="180" y="290" width="640" height="40" rx="14" fill="url(#go)"/>'
    b+=P("M206,330H794L842,560L794,806H206L158,560Z","url(#m)",'stroke="#152A5B" stroke-width="8" stroke-linejoin="round"')
    b+=P("M238,358H762L804,560L762,778H238L196,560Z","url(#g)",'stroke="url(#go)" stroke-width="9" stroke-linejoin="round"')
    b+='<rect x="180" y="804" width="640" height="40" rx="14" fill="url(#go)"/>'+P("M240,844H760L806,950Q806,962 794,962H206Q194,962 194,950Z","url(#m)")
    ink="#1B2F63"; t,y=stack([("رمضان",440),("مبارك",400)],500,384,14,ink); b+=t+en("Ramadan Mubarak",500,926,w=470,fill="#FFE9A8",track=3)
    return d,b

@sticker
def eid():                                          # the crescent holds the words
    d=rad("go",330,300,820,[(0,"#FFEDB0"),(0.4,"#F9C84E"),(1,"#DB8F22")])+rad("n",560,560,430,[(0,"#1F8A57"),(1,"#0C4A34")])
    b=C(500,500,440,"url(#go)")+C(552,462,356,"url(#n)")+C(552,462,336,"none",'stroke="#F6CF6B" stroke-width="4" stroke-opacity="0.55"')
    for x,y0,y,r in ((408,150,196,20),(552,110,150,26),(696,150,196,20)): b+=f'<path d="M{x},{y0-6}V{y}" stroke="#F6CF6B" stroke-width="4"/>'+star5(x,y+r*0.8,r,"#FFE08A")
    b+=block([("عيد",290),("مبارك",400)],[("Eid Mubarak",350)],552,498,12,34,CREAM)
    return d,b

@sticker
def praying():                                      # a prayer mat
    d=lin("r",[(0,"#9E2B3C"),(1,"#741A2D")])+rad("g",500,900,640,[(0,"#FFE3A0"),(0.22,"#F3B95A",0.85),(0.6,"#C65A4A",0.35),(1,"#7A1C30",0)])+lin("in",[(0,"#5C1326"),(1,"#7A1C30")])
    x0,x1,y0,y1=160,840,96,904; b=""
    for y,s in ((y0,-1),(y1,1)):
        for k in range(24): x=x0+16+k*(x1-x0-32)/23; b+=f'<path d="M{f(x)},{y}V{y+s*44}" stroke="#F0CF8A" stroke-width="13" stroke-linecap="round"/>'
    b+=f'<rect x="{x0}" y="{y0}" width="{x1-x0}" height="{y1-y0}" rx="10" fill="url(#r)"/><rect x="{x0+26}" y="{y0+26}" width="{x1-x0-52}" height="{y1-y0-52}" fill="none" stroke="#F0CF8A" stroke-width="7"/>'
    for k in range(13):                             # a run of small diamonds round the border
        x=x0+50+k*(x1-x0-100)/12
        for y in (y0+54,y1-54): b+=P(f"M{f(x)},{y-13}L{f(x+13)},{y}L{f(x)},{y+13}L{f(x-13)},{y}Z","#F0CF8A")
    for k in range(1,15):
        y=y0+54+k*(y1-y0-108)/15
        for x in (x0+50,x1-50): b+=P(f"M{x},{f(y-13)}L{x+13},{f(y)}L{x},{f(y+13)}L{x-13},{f(y)}Z","#F0CF8A")
    b+=f'<rect x="{x0+80}" y="{y0+82}" width="{x1-x0-160}" height="{y1-y0-164}" fill="#B23A45" stroke="#F0CF8A" stroke-width="6"/>'
    A=arch(500,460,196,816,420); b+=P(A,"url(#in)")+P(A,"url(#g)")+P(A,"none",'stroke="#F0CF8A" stroke-width="7"')
    b+='<path d="M500,206V262" stroke="#F0CF8A" stroke-width="5"/>'+P("M470,268Q500,240 530,268L538,292Q546,330 518,346H482Q454,330 462,292Z","#FFE3A0")+P("M500,288Q516,310 500,326Q484,310 500,288Z","#E0742F")+'<rect x="484" y="350" width="32" height="8" rx="4" fill="#FFE3A0"/>' 
    b+=en("Praying",500,512,w=392,wght=900,track=0)+en("Call you",500,616,w=318,wght=800,track=0)+en("after",500,700,w=190,wght=800,track=0)
    return d,b

def place_scene(uid,name,mk=0.96):
    """The building large, between its two minarets on one strip of floor: every measure the same in all three."""
    d=lin("fl",[(0,"#F8E8C6"),(1,"#DDBF8A")]); foot=930
    b='<rect x="56" y="912" width="888" height="46" rx="20" fill="url(#fl)"/>'
    bx=art_box(re.search(r'<g transform.*</g>',open(f"art/{name}.svg").read(),re.S).group(0)); bk=1.30; print(name,bx,round(bk,3))
    raw=open("art/minarets.svg").read(); ps=re.findall(r'<path[^>]*/>',raw); assert len(ps)==2; head=re.search(r'<g transform="[^"]*">',raw).group(0)
    for q in (0,1):                                 # each minaret on its own, moved to stand just outside the building
        m=art_box(f'{head}{ps[q]}</g>'); cx=(m[0]+m[2])/2; tx=500+(-1 if cx<512 else 1)*402
        b+=f'<g transform="translate({f(tx-cx*mk)} {f(foot-m[3]*mk)}) scale({mk})">{head}{ps[q]}</g></g>'
    return d,b+art(name,f(500-512*bk),f(foot-954.4*bk),bk,uid)
BOX={}
def art_box(inner):
    if inner not in BOX:
        import os; n=f"out/box{os.getpid()}.png"; shot(f'<svg xmlns="http://www.w3.org/2000/svg" width="1024" height="1024" viewBox="0 0 1024 1024">{inner}</svg>',n,1024,1024); BOX[inner]=Image.open(n).convert("RGBA").getchannel("A").getbbox(); os.remove(n)
    return BOX[inner]
@sticker
def makkah(): return place_scene("mk","kaaba")
@sticker
def madinah(): return place_scene("md","nabawi")
@sticker
def aqsa(): return place_scene("aq","rock")

@sticker
def hajj():                                         # a luggage tag
    d=lin("t",[(0,"#F3E3C2"),(1,"#DDBE86")])+rad("g",500,900,640,[(0,"#FFF8E2"),(0.5,"#FBE6B6",0.6),(1,"#E9CE98",0)])+lin("b",[(0,"#8A5A2B"),(1,"#6B4220")])
    T="M356,60H644Q664,60 678,74L806,202Q820,216 820,236V916Q820,948 788,948H212Q180,948 180,916V236Q180,216 194,202L322,74Q336,60 356,60Z"
    b=P(T,"url(#t)")+P(T,"url(#g)")+P("M366,92H634Q650,92 660,102L778,220Q788,230 788,246V900Q788,916 772,916H228Q212,916 212,900V246Q212,230 222,220L340,102Q350,92 366,92Z","none",'stroke="#A8743A" stroke-width="6" stroke-dasharray="20 13" stroke-linecap="round"')
    b+=C(500,166,46,"url(#b)")+C(500,166,25,"#FFF9EC")
    b+=art("kaaba",f(500-512*0.72),f(566-954.4*0.72),0.72,"hj")+'<rect x="306" y="560" width="388" height="13" rx="6" fill="#B98B4B"/>'
    ink="#2A2118"; t,y=stack([("حج مبرور",470)],500,612,0,ink); b+=t+en("Hajj Mabrur",500,872,w=390,fill=ink,track=3)
    return d,b

@sticker
def friday():                                       # the cave, and the Book open in its light
    d=lin("k",[(0,"#4A4F63"),(1,"#2A2D3D")])+rad("g",500,560,430,[(0,"#FFF7DA"),(0.42,"#FFE197"),(0.8,"#F4AE45"),(1,"#D98427")])+'<clipPath id="cv"><path d="M196,700C176,520 214,330 340,238C440,166 580,170 672,246C782,336 824,520 806,700Z"/></clipPath>'
    b=P("M70,936C50,820 84,720 78,610C74,470 150,380 176,286C206,180 330,150 402,86C470,36 584,48 640,104C706,160 812,178 842,290C868,384 934,470 926,610C920,720 950,820 930,936Q928,956 906,956H94Q72,956 70,936Z","url(#k)")
    for q in ("M176,286L250,330L214,430","M842,290L772,350L812,440","M402,86L430,160L520,140L560,176","M78,610L150,640L140,700","M926,610L858,634L866,700"): b+=f'<path d="{q}" fill="none" stroke="#5E647B" stroke-width="8" stroke-linecap="round" stroke-linejoin="round" stroke-opacity="0.75"/>'
    b+=P("M196,700C176,520 214,330 340,238C440,166 580,170 672,246C782,336 824,520 806,700Z","url(#g)")
    b+=f'<g clip-path="url(#cv)">'+"".join(P(f"M500,470L{f(500+700*math.cos(a-0.055))},{f(470+700*math.sin(a-0.055))}L{f(500+700*math.cos(a+0.055))},{f(470+700*math.sin(a+0.055))}Z","#FFFBE8",'fill-opacity="0.5"') for a in [math.pi+math.pi*k/10 for k in range(11)])+'</g>'
    bx=art_box(re.search(r'<g transform.*</g>',open("art/quran.svg").read(),re.S).group(0)); k=470/(bx[2]-bx[0]); b+=f'<g transform="translate({f(500-(bx[0]+bx[2])/2*k)} {f(676-bx[3]*k)}) scale({k:.4f})">'+re.search(r'<g transform.*</g>',open("art/quran.svg").read(),re.S).group(0).replace('fill="#000"','fill="#2A2030"')+'</g>'
    b+=en("It\u2019s Friday",500,806,w=400,wght=900,track=0)+en("Read al-Kahf",500,892,w=430,wght=800,fill="#FFDF90",track=0)
    return d,b

@sticker
def on_my_way():                                    # a map pin with the masjid inside
    d=lin("p",[(0,"#22A06B"),(1,"#0B5C40")])+rad("g",500,560,330,[(0,"#FFFDF2"),(0.6,"#FFF1CC"),(1,"#FAD98F")])
    b=P("M500,968C470,968 452,934 420,890C330,768 120,610 120,408C120,198 290,40 500,40C710,40 880,198 880,408C880,610 670,768 580,890C548,934 530,968 500,968Z","url(#p)")
    b+=C(500,404,302,"url(#g)")+'<clipPath id="in"><circle cx="500" cy="404" r="302"/></clipPath>'
    G="#0E6A49"; b+='<g clip-path="url(#in)">'
    b+=P("M500,196C520,244 640,270 640,372H360C360,270 480,244 500,196Z",G)+f'<rect x="494" y="166" width="12" height="44" rx="5" fill="{G}"/>'+moon(500,152,20,G,ox=0.42,oy=-0.3,r=0.78)
    b+=f'<rect x="318" y="372" width="364" height="140" fill="{G}"/>'+P(arch(500,86,404,512,456),"#FFF1CC")+"".join(P(arch(x,44,414,480,440),"#FFF1CC") for x in (376,432,568,624))
    for x in (270,730): b+=f'<rect x="{x-17}" y="300" width="34" height="212" fill="{G}"/><rect x="{x-26}" y="332" width="52" height="14" rx="4" fill="{G}"/>'+P(f"M{x},238C{x+4},262 {x+20},276 {x+20},302H{x-20}C{x-20},276 {x-4},262 {x},238Z",G)
    b+='</g>'+P("M206,476H794Q842,476 842,524V612Q842,660 794,660H206Q158,660 158,612V524Q158,476 206,476Z","#FFF9EC",'stroke="#0B5C40" stroke-width="9"')
    b+=en("On my way",500,560,w=440,wght=900,fill="#0B4A33",track=0)+en("to the masjid",500,628,w=390,wght=800,fill="#0E6A49",track=0)
    return d,b

@sticker
def palestine():                                    # the flag from the Al-Adhan icon over its name
    raw=re.search(r'<g transform.*</g>',open("art/flag.svg").read(),re.S).group(0); bx=art_box(raw); k=800/(bx[2]-bx[0])
    b=f'<clipPath id="pc"><rect x="0" y="0" width="1000" height="642"/></clipPath><g clip-path="url(#pc)">'+art("flag",f(500-(bx[0]+bx[2])/2*k),f(40-bx[1]*k),k,"pl")+"</g>"
    p,q=place(AR,"فلسطين",500,634,w=600,anchor="mt",attr='fill="#161616"'); b+=p
    b+=place(EN,"Free Palestine",500,q[3]+26,w=560,wght=900,anchor="mt",attr='fill="#0F7A3D"')[0]
    return "",f'<g transform="translate(110 40) scale(0.78)">{b}</g>'

def make(n):
    d,b=S[n](); return finish(n,b,d,close=95 if n=='palestine' else 26)
def sheet(names,out,cols=4,cell=330,bg=((255,255,255),(0,0,0))):
    rows=math.ceil(len(names)/cols); W=Image.new("RGB",(cols*cell*len(bg),rows*cell))
    for j,c in enumerate(bg):
        W.paste(Image.new("RGB",(cols*cell,rows*cell),c),(j*cols*cell,0))
        for i,n in enumerate(names):
            im=Image.open(f"out/{n}.png"); im=im.resize((cell-20,cell-20),Image.LANCZOS); W.paste(im,(j*cols*cell+i%cols*cell+10,i//cols*cell+10),im)
    W.save(out)

if __name__=="__main__":
    ns=sys.argv[1:] or list(S)
    with ProcessPoolExecutor(6) as ex: [print(r) for r in ex.map(make,ns)]
    sheet(ns,"sheet.png",min(4,len(ns)),bg=((255,255,255),))
