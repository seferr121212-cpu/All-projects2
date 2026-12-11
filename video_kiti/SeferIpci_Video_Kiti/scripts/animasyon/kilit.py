import sys as _s, os as _o; _s.path.insert(0,_o.path.join(_o.path.dirname(_o.path.abspath(__file__)),'..','..')); from config import *
import sys
from common import *
from crests import pair,crest
bg=BG()
RED=(227,34,33); WHITE=(245,245,245); YEL=(255,214,0); GREY=(170,170,176)
D=30.0
ITEMS=[("DURAN TOPLAR","Savunmayı doğru konumlandırmalıyız",2.8),
       ("OYUN KONTROLÜ","Zor deplasmanda bile topa daha fazla sahip olup oyunun kontrolünü almalıyız",8.4),
       ("RAKİBİ BOZMAK","Rakibin bizi bozmasına izin vermemeliyiz",16.0),
       ("KONTRALAR","Kontraya çıktıklarında hızlı müdahale etmeliyiz",21.2)]
def tag(text,col=YEL,fg=(10,10,10),sz=34):
    f=A(sz); bb=f.getbbox(text); tw=bb[2]-bb[0]
    im=Image.new('RGBA',(tw+44,sz+26),(0,0,0,0)); d=ImageDraw.Draw(im)
    d.rounded_rectangle((0,0,im.width-1,im.height-1),10,fill=col+(255,)); d.text((im.width//2,im.height//2+1),text,font=f,fill=fg,anchor='mm'); return im
TITLE=Image.new('RGBA',(1100,114),(0,0,0,0)); _d=ImageDraw.Draw(TITLE)
_d.text((6,50),'MAÇIN KİLİT NOKTALARI',font=A(84),fill=(0,0,0,150),anchor='lm'); _d.text((0,44),'MAÇIN KİLİT NOKTALARI',font=A(84),fill=WHITE,anchor='lm')
TAG=pair(crest('lev'),crest('bjk'))
RW,RH=1620,172
import math
def icon(d,k,cx,cy,col):
    S=4; R=62; n=2*R+8
    im=Image.new('RGBA',(n*S,n*S),(0,0,0,0)); g=ImageDraw.Draw(im); c=n*S//2
    def P(x,y): return (c+x*S,c+y*S)
    w=6*S
    g.ellipse((c-R*S,c-R*S,c+R*S,c+R*S),fill=(40,40,46,255),outline=col,width=5*S)
    if k==0:   # korner bayragi
        g.line([P(-14,-38),P(-14,38)],fill=col,width=w)
        g.polygon([P(-14,-38),P(24,-26),P(-14,-12)],fill=col)
        g.arc((c+(-14-26)*S,c+(38-26)*S,c+(-14+26)*S,c+(38+26)*S),180,270,fill=col,width=4*S)
        g.line([P(-26,38),P(6,38)],fill=col,width=w)
    elif k==1: # futbol topu
        r=36
        g.ellipse((c-r*S,c-r*S,c+r*S,c+r*S),outline=col,width=5*S)
        pts=[P(13*math.cos(math.radians(-90+72*i)),13*math.sin(math.radians(-90+72*i))) for i in range(5)]
        g.polygon(pts,fill=col)
        for i in range(5):
            a=math.radians(-90+72*i)
            g.line([P(13*math.cos(a),13*math.sin(a)),P(r*math.cos(a),r*math.sin(a))],fill=col,width=4*S)
    elif k==2: # pres: icten disa dogru yakinlasan oklar
        for a in (0,90,180,270):
            ca,sa=math.cos(math.radians(a)),math.sin(math.radians(a))
            x0,y0=ca*42,sa*42; x1,y1=ca*16,sa*16
            g.line([P(x0,y0),P(x1,y1)],fill=col,width=w)
            px,py=-sa,ca
            g.polygon([P(ca*10,sa*10),P(x1+px*11+ca*6,y1+py*11+sa*6),P(x1-px*11+ca*6,y1-py*11+sa*6)],fill=col)
        g.ellipse((c-5*S,c-5*S,c+5*S,c+5*S),fill=col)
    else:      # kontra: hizli ileri oklari
        for off in (-18,6):
            g.line([P(off-8,-26),P(off+14,0)],fill=col,width=8*S); g.line([P(off+14,0),P(off-8,26)],fill=col,width=8*S)
        for y in (-32,32):
            g.line([P(-42,y),P(-24,y)],fill=col,width=4*S)
    im=im.resize((n,n),Image.LANCZOS)
    d._image.alpha_composite(im,(int(cx-n//2),int(cy-n//2)))
def row(k,lt,active):
    title,desc,_=ITEMS[k]
    im=Image.new('RGBA',(RW+40,RH+40),(0,0,0,0)); d=ImageDraw.Draw(im)
    o=20
    fill=(26,26,30,255); line=YEL+(255,) if active else (70,70,78,255)
    d.rounded_rectangle((o,o,o+RW,o+RH),26,fill=fill,outline=line,width=5 if active else 3)
    bx=o+26; d.rounded_rectangle((bx,o+24,bx+120,o+RH-24),18,fill=YEL+(255,))
    d.text((bx+60,o+RH//2+3),str(k+1),font=A(96),fill=(10,10,10),anchor='mm')
    d.text((bx+160,o+RH//2-38),title,font=A(70),fill=WHITE,anchor='lm')
    f=M(34,"SemiBold") if len(desc)<60 else M(29,"SemiBold")
    d.text((bx+160,o+RH//2+40),desc,font=f,fill=(210,210,216),anchor='lm')
    icon(d,k,o+RW-90,o+RH//2,YEL if active else GREY)
    return im
def render(t,f):
    fr=bg.frame(f)
    pt=eo3(prog(t,0,0.7)); paste_a(fr,TITLE,(150,26-int((1-pt)*40)),pt)
    pt2=eo3(prog(t,0.25,0.9)); paste_a(fr,TAG,(1770-TAG.width,34+int((1-pt2)*20)),pt2)
    y0=214
    for k in range(4):
        st=ITEMS[k][2]
        pr=eo3(prog(t,st,st+0.7))
        if pr<=0: continue
        nxt=ITEMS[k+1][2] if k<3 else 1e9
        active = t<nxt-0.3 if k<3 else True
        im=row(k,t-st,active)
        paste_a(fr,im,(130+int((1-pr)*220),y0+k*(RH+26)-20),pr)
    fo=prog(t,D-0.7,D)
    if fo>0: fr.alpha_composite(Image.new('RGBA',(W,H),(0,0,0,int(255*fo))))
    return fr
if __name__=='__main__':
    if len(sys.argv)>1:
        for tt in [3.8,9.5,17,25]:
            render(tt,int(tt*30)).convert('RGB').save(f'{TMP}k_{tt}.jpg',quality=88)
    else:
        encode(CIKTI+'Maçın_Kilit_Noktaları.mp4'.replace('ç','c').replace('ı','i').replace('ğ','g'),int(D*FPS),render)
