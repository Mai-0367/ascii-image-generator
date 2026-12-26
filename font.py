# 生成 Zihui.ttf：干净的盲文点 + 数码管数字
from fontTools.fontBuilder import FontBuilder
from fontTools.pens.ttGlyphPen import TTGlyphPen
import math
def dot(p,x,y,r=88):
    n=8;k=r/math.cos(math.pi/n);on=[(x+r*math.cos(2*math.pi*i/n),y+r*math.sin(2*math.pi*i/n)) for i in range(n)];of=[(x+k*math.cos(2*math.pi*(i+.5)/n),y+k*math.sin(2*math.pi*(i+.5)/n)) for i in range(n)]
    R=lambda q:(round(q[0]),round(q[1])); p.moveTo(R(on[0]))
    for i in range(n-1,-1,-1): p.qCurveTo(R(of[i]),R(on[i]))
    p.closePath()
g={".notdef":TTGlyphPen(None).glyph()};cm={}
for v in range(256):
    p=TTGlyphPen(None)
    for b,(c,r) in enumerate([(0,0),(0,1),(0,2),(1,0),(1,1),(1,2),(0,3),(1,3)]):
        if v>>b&1: dot(p,150+300*c,700-268*r)
    n=f"b{v:02x}";g[n]=p.glyph();cm[0x2800+v]=n
# 七段：带斜切口
X0,X1,YB,YM,YT,T,G=75,525,0,400,800,34,14
def h(p,y): p.moveTo((X0+G+T,y+T));p.lineTo((X1-G-T,y+T));p.lineTo((X1-G,y));p.lineTo((X1-G-T,y-T));p.lineTo((X0+G+T,y-T));p.lineTo((X0+G,y));p.closePath()
def v(p,x,a,b): p.moveTo((x,b-G));p.lineTo((x+T,b-G-T));p.lineTo((x+T,a+G+T));p.lineTo((x,a+G));p.lineTo((x-T,a+G+T));p.lineTo((x-T,b-G-T));p.closePath()
seg=dict(a=lambda p:h(p,YT),b=lambda p:v(p,X1,YM,YT),c=lambda p:v(p,X1,YB,YM),d=lambda p:h(p,YB),e=lambda p:v(p,X0,YB,YM),f=lambda p:v(p,X0,YM,YT),g=lambda p:h(p,YM))
for i,s in enumerate("abcdef bc abged abgcd fgbc afgcd afgedc abc abcdefg abcdfg".split()):
    p=TTGlyphPen(None);[seg[k](p) for k in s];g[f"d{i}"]=p.glyph();cm[48+i]=f"d{i}"
f=FontBuilder(1000,isTTF=True);f.setupGlyphOrder(list(g));f.setupCharacterMap(cm);f.setupGlyf(g)
f.setupHorizontalMetrics({n:(600,getattr(g[n],"xMin",0) or 0) for n in g});f.setupHorizontalHeader(ascent=850,descent=-250)
f.setupNameTable(dict(familyName="Zihui",styleName="Regular",uniqueFontIdentifier="Zihui-Regular",fullName="Zihui Regular",psName="Zihui-Regular",version="1.0"));f.setupOS2(sTypoAscender=850,sTypoDescender=-250);f.setupPost();f.save("Zihui.ttf")

# ---- ZihuiSym.ttf：花纹符号 ----
def poly(p,pts): 
    p.moveTo(tuple(map(round,pts[0])));[p.lineTo(tuple(map(round,q))) for q in pts[1:]];p.closePath()
def rect(p,a,b,c,d): poly(p,[(a,b),(a,d),(c,d),(c,b)])
def circ(p,r,cw=True):
    n=12;k=r/math.cos(math.pi/n);P=lambda R,i:(round(500+R*math.cos(2*math.pi*i/n)),round(350+R*math.sin(2*math.pi*i/n)))
    ix=range(n-1,-1,-1) if cw else range(n)
    p.moveTo(P(r,0))
    for i in ix: p.qCurveTo(P(k,i+.5),P(r,i if cw else i+1))
    p.closePath()
g={".notdef":TTGlyphPen(None).glyph()};cm={}
def add(ch,fn):
    p=TTGlyphPen(None);fn(p);n="s%04X"%ord(ch);g[n]=p.glyph();cm[ord(ch)]=n
P=lambda r,a:(500+r*math.cos(math.radians(a)),350+r*math.sin(math.radians(a)))
add("●",lambda p:circ(p,400));add("○",lambda p:(circ(p,400),circ(p,320,False)))
add("■",lambda p:rect(p,120,-30,880,730));add("□",lambda p:(rect(p,120,-30,880,730),poly(p,[(195,45),(805,45),(805,655),(195,655)])))
add("◆",lambda p:poly(p,[P(460,a) for a in(90,0,-90,-180)]));add("▲",lambda p:poly(p,[P(470,a) for a in(90,-30,-150)]))
add("★",lambda p:poly(p,[P(470 if i%2==0 else 190,90-36*i) for i in range(10)]))
add("─",lambda p:rect(p,50,315,950,385));add("│",lambda p:rect(p,465,-100,535,800))
def plus(p,r,t,rot=0):
    q=[(-t,r),(t,r),(t,t),(r,t),(r,-t),(t,-t),(t,-r),(-t,-r),(-t,-t),(-r,-t),(-r,t),(-t,t)];c,s=math.cos(rot),math.sin(rot);poly(p,[(500+x*c-y*s,350+x*s+y*c) for x,y in q])
add("┼",lambda p:plus(p,450,33));add("＋",lambda p:plus(p,400,62));add("×",lambda p:plus(p,420,58,math.pi/4))
def heart(p):
    p.moveTo((500,-60));p.qCurveTo((60,260),(60,480));p.qCurveTo((60,720),(290,720));p.qCurveTo((430,720),(500,570));p.qCurveTo((570,720),(710,720));p.qCurveTo((940,720),(940,480));p.qCurveTo((940,260),(500,-60));p.closePath()
add("♥",heart)
f=FontBuilder(1000,isTTF=True);f.setupGlyphOrder(list(g));f.setupCharacterMap(cm);f.setupGlyf(g)
f.setupHorizontalMetrics({n:(1000,getattr(g[n],"xMin",0) or 0) for n in g});f.setupHorizontalHeader(ascent=850,descent=-250)
f.setupNameTable(dict(familyName="ZihuiSym",styleName="Regular",uniqueFontIdentifier="ZihuiSym-Regular",fullName="ZihuiSym Regular",psName="ZihuiSym-Regular",version="1.0"));f.setupOS2(sTypoAscender=850,sTypoDescender=-250);f.setupPost();f.save("ZihuiSym.ttf")

# 写回网页
import base64,re
t=open("ASCII图片生成.html").read()
for k,n in(("ZF","Zihui"),("ZS","ZihuiSym")):
    b=base64.b64encode(open(n+".ttf","rb").read()).decode();t=re.sub(rf"const {k}='[^']*'",lambda m:f"const {k}='{b}'",t)
open("ASCII图片生成.html","w").write(t)
