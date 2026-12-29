# Text as outlines, placed by its real ink, so nothing sits off centre.
import uharfbuzz as hb, functools
from fontTools.ttLib import TTFont
from fontTools.varLib import instancer
from fontTools.pens.svgPathPen import SVGPathPen
from fontTools.pens.transformPen import TransformPen
from fontTools.pens.boundsPen import BoundsPen
import io, os
F=os.path.join(os.path.dirname(os.path.abspath(__file__)),"fonts/")
@functools.lru_cache(None)
def load(name,wght=None):
    f=TTFont(F+name)
    if wght: f=instancer.instantiateVariableFont(f,{"wght":wght})
    b=io.BytesIO(); f.save(b); face=hb.Face(b.getvalue()); return TTFont(io.BytesIO(b.getvalue())),hb.Font(face)
def text(name,s,wght=None,track=0,feats=None):
    """-> path data at 1000 units per em, y down, and its ink box."""
    f,h=load(name,wght); buf=hb.Buffer(); buf.add_str(s); buf.guess_segment_properties(); hb.shape(h,buf,feats or {})
    gs=f.getGlyphSet(); order=f.getGlyphOrder(); k=1000/f["head"].unitsPerEm
    sp=SVGPathPen(gs,ntos=lambda v:f"{v:.1f}"); bp=BoundsPen(gs); x=y=0
    for i,p in zip(buf.glyph_infos,buf.glyph_positions):
        g=gs[order[i.codepoint]]; T=(k,0,0,-k,(x+p.x_offset)*k,-(y+p.y_offset)*k)
        assert i.codepoint!=0,(name,s,"missing glyph")
        g.draw(TransformPen(sp,T)); g.draw(TransformPen(bp,T)); x+=p.x_advance+track/k; y+=p.y_advance
    return sp.getCommands(),bp.bounds
def place(name,s,cx,cy,w=None,h=None,size=None,wght=None,track=0,anchor="mm",attr='fill="#fff"',feats=None):
    """Scale to fit w and/or h (ink), or to a size, and put the ink's middle at cx, cy. Returns svg and the placed box."""
    d,(x0,y0,x1,y1)=text(name,s,wght,track,feats); W,H=x1-x0,y1-y0
    k=size/1000 if size else min([v for v in ((w/W) if w else None,(h/H) if h else None) if v])
    ax={"l":x0,"m":(x0+x1)/2,"r":x1}[anchor[0]]; ay={"t":y0,"m":(y0+y1)/2,"b":y1,"o":0}[anchor[1]]
    return f'<path transform="translate({cx-ax*k:.2f} {cy-ay*k:.2f}) scale({k:.5f})" d="{d}" {attr}/>',(cx+(x0-ax)*k,cy+(y0-ay)*k,cx+(x1-ax)*k,cy+(y1-ay)*k)
