import sys as _s, os as _o; _s.path.insert(0,_o.path.join(_o.path.dirname(_o.path.abspath(__file__)),'..','..')); from config import *
import sys
from common import *
bjk_l,lev_l=load_logos(); bg=BG()
U=GIRDILER
RED=(227,34,33); WHITE=(245,245,245); YEL=(255,214,0); GREY=(170,170,176)
def black_to_alpha(img):
    a=np.array(img.convert('RGB')).astype(np.float32); al=np.clip(a.max(axis=2)*3.2,0,255)
    return Image.fromarray(np.dstack([a.astype(np.uint8),al.astype(np.uint8)]))
EL=black_to_alpha(Image.open(U+'7c8e5be1-image.png'))
BLR=Image.open(U+'0ac053f9-image.png').convert('RGB')
BLR=BLR.crop(ImageChops.invert(BLR.convert('L')).point(lambda v:255 if v>30 else 0).getbbox())
def white_card(img,h,pad=16,r=20):
    im=fit(img.convert('RGBA'),h); c=Image.new('RGBA',(im.width+2*pad,im.height+2*pad),(0,0,0,0)); c.paste((255,255,255,255),(0,0,c.width,c.height),rr_mask(c.width,c.height,r)); c.paste(im,(pad,pad)); return c
BLC=white_card(BLR,120); ELF=fit(EL,150)
# photo
ph=Image.open(U+'520a63d9-image.png').convert('RGB').crop((50,105,356,540)).resize((612,870),Image.LANCZOS)
_strip=ph.crop((12,14,104,150)).resize((196,148),Image.LANCZOS)
_sa=np.array(_strip).astype(np.float32); _tgt=np.array(ph.crop((575,160,604,200))).astype(np.float32).reshape(-1,3).mean(0)
_sa+= (_tgt-_sa.reshape(-1,3).mean(0)); _strip=Image.fromarray(np.clip(_sa,0,255).astype(np.uint8))
_fm=Image.new('L',(196,148),0); ImageDraw.Draw(_fm).rectangle((24,0,196,124),fill=255); _fm=_fm.filter(ImageFilter.GaussianBlur(14))
ph.paste(_strip,(420,8),_fm)
ph=ph.crop((8,10,604,736)).resize((520,630),Image.LANCZOS).convert('RGBA')
CW,CH=520,630
card=Image.new('RGBA',(CW,CH+110),(0,0,0,0)); cm=rr_mask(CW,CH+110,28)
base=Image.new('RGBA',(CW,CH+110),(14,14,16,255)); base.paste(ph,(0,0)); base.putalpha(cm)
ImageDraw.Draw(base).rounded_rectangle((0,0,CW-1,CH+109),28,outline=RED+(255,),width=5)
bd=ImageDraw.Draw(base); bd.text((34,CH+52),'MAZA',font=A(84),fill=WHITE,anchor='lm'); bd.rounded_rectangle((34,CH+96,34+200,CH+101),3,fill=RED+(255,))
LEVC=fit(lev_l,92); base.alpha_composite(LEVC,(CW-LEVC.width-22,CH+8))
bd.rounded_rectangle((352,12,CW-14,126),18,fill=RED+(255,)); bd.text((435,60),'30',font=A(76),fill=WHITE,anchor='mm'); bd.text((435,104),'FORMA NO',font=M(15,'ExtraBold'),fill=(255,255,255),anchor='mm')
CARD=base
def txt(t,font,fill=WHITE,anchor='lm'):
    w=int(ImageDraw.Draw(Image.new('RGBA',(1,1))).textlength(t,font=font))+24; h=int(font.size*1.5)
    im=Image.new('RGBA',(w,h),(0,0,0,0)); ImageDraw.Draw(im).text((12 if anchor[0]=='l' else w//2,h//2),t,font=font,fill=fill,anchor=anchor); return im
def alpha(im,a):
    im=im.copy(); im.putalpha(im.split()[3].point(lambda v:int(v*a))); return im
def underline(layer,x0,x1,y,col=RED,a=255,th=5): ImageDraw.Draw(layer).rounded_rectangle((x0,y,max(x1,x0+1),y+th),2,fill=col+(a,))
def stat(fr,t,t0,cx,cy,val,label,suffix='',big=170,col=WHITE,lw=1.0):
    p=eo3(prog(t,t0,t0+0.55)); 
    if p<=0: return
    c=eo3(prog(t,t0+0.1,t0+1.0)); v=round(val*c)
    n=txt(f'{v}{suffix}',A(big),col,'mm'); l=txt(label,M(34,'ExtraBold'),WHITE,'mm')
    paste_a(fr,n,(cx-n.width//2,cy-n.height//2+int((1-p)*40)),p)
    lay=Image.new('RGBA',(l.width+20,l.height+20),(0,0,0,0)); lay.alpha_composite(l,(10,0)); 
    w=int(l.width*p); underline(lay,10,10+w,l.height+2)
    paste_a(fr,lay,(cx-lay.width//2,cy+big//2+4+int((1-p)*30)),p)
def donut(fr,cx,cy,r,frac,col,t,t0):
    s=eo3(prog(t,t0,t0+1.2))*frac; S=r*2+60; im=Image.new('RGBA',(S*2,S*2),(0,0,0,0)); d=ImageDraw.Draw(im); c=S; R=r*2
    d.ellipse((c-R,c-R,c+R,c+R),outline=(60,60,66,255),width=34)
    if s>0.002: d.arc((c-R,c-R,c+R,c+R),-90,-90+360*s,fill=col+(255,),width=34)
    im=im.resize((S,S),Image.LANCZOS); paste_a(fr,im,(cx-S//2,cy-S//2))
S1,S2,S3,D=0.0,5.4,10.2,15.4
def render(t,f):
    fr=bg.frame(f)
    cp=back(prog(t,0.1,0.8)); 
    cy0=130+int((1-eo3(prog(t,0.1,0.8)))*60)
    # card gentle float
    fl=int(6*math.sin(t*1.6))
    paste_a(fr,CARD,(110,cy0+fl-30+ (0)),clamp(cp))
    scene=0 if t<S2 else (1 if t<S3 else 2)
    def sc(a,b): return min(prog(t,a,a+0.35),1-prog(t,b-0.35,b))
    # scene 1
    X=760
    if t<S2+0.4:
        a=sc(S1+0.0,S2) if t>0.4 else 1
        lay=Image.new('RGBA',(W,H),(0,0,0,0))
        hd=txt('BUNDESLIGA',A(78),WHITE,'lm'); lay.alpha_composite(hd,(X,138)); underline(lay,X+10,X+10+int(hd.width*eo3(prog(t,0.5,1.1)))-20,230)
        lay.alpha_composite(BLC,(W-90-BLC.width,92))
        tg=Image.new('RGBA',(300,56),(0,0,0,0)); ImageDraw.Draw(tg).rounded_rectangle((0,0,299,55),10,fill=YEL+(255,)); ImageDraw.Draw(tg).text((150,29),'2026-27 SEZONU',font=A(34),fill=(10,10,10),anchor='mm'); lay.alpha_composite(tg,(X+10,262))
        fr2=Image.new('RGBA',(W,H),(0,0,0,0))
        stat(fr2,t,0.9,1010,520,25,'KİLİT PAS'); stat(fr2,t,1.15,1010,820,70,'TOPLA BULUŞMA')
        # ranks
        def rank(cy,val,t0):
            p=eo3(prog(t,t0,t0+0.55))
            if p<=0: return
            n=txt(f'{val}.',A(150),YEL,'mm'); l=txt('SIRA',M(34,'ExtraBold'),WHITE,'mm')
            paste_a(fr2,n,(1440-n.width//2,cy-n.height//2+int((1-p)*40)),p)
            lay2=Image.new('RGBA',(l.width+20,l.height+20),(0,0,0,0)); lay2.alpha_composite(l,(10,0)); underline(lay2,10,10+int(l.width*p),l.height+2,YEL)
            paste_a(fr2,lay2,(1440-lay2.width//2,cy+80),p)
        rank(520,6,1.6); rank(820,4,1.85)
        fr2.alpha_composite(lay); fr2=alpha(fr2,a) if a<1 else fr2
        fr.alpha_composite(fr2)
    if S2-0.2<=t<S3+0.4:
        a=sc(S2,S3); lay=Image.new('RGBA',(W,H),(0,0,0,0)); tt=t-S2
        hd=txt('SEZON İSTATİSTİKLERİ',A(78),WHITE,'lm'); lay.alpha_composite(hd,(X,138)); underline(lay,X+10,X+10+int(hd.width*eo3(prog(tt,0.2,0.8)))-20,230)
        stat(lay,tt,0.5,X+170,540,16,'MAÇ',big=230); stat(lay,tt,0.8,X+560,540,4,'GOL',big=230,col=YEL); stat(lay,tt,1.1,X+950,540,4,'ASİST',big=230,col=YEL)
        pl=prog(tt,2.0,2.6)
        if pl>0:
            c=txt('GOL + ASİST = 8 GOL KATKISI',A(60),WHITE,'mm'); paste_a(lay,c,(X+550-c.width//2,860+int((1-eo3(pl))*20)),eo3(pl))
        fr.alpha_composite(alpha(lay,a))
    if S3-0.2<=t:
        a=sc(S3,D+0.35) if t<D-0.4 else 1; lay=Image.new('RGBA',(W,H),(0,0,0,0)); tt=t-S3
        hd=txt('PAS YÜZDESİ',A(78),WHITE,'lm'); lay.alpha_composite(hd,(X,138)); underline(lay,X+10,X+10+int(hd.width*eo3(prog(tt,0.2,0.8)))-20,230)
        for k,(logo,frac,col,pct,ratio,mac,cx,name) in enumerate([(BLC,0.80,RED,80,'311 / 386',11,X+250,'BUNDESLIGA'),(None,0.89,YEL,89,'94 / 105',4,X+800,'AVRUPA LİGİ')]):
            t0=0.4+0.45*k; p=eo3(prog(tt,t0,t0+0.5)); cy=560
            if p<=0: continue
            donut(lay,cx,cy,128,frac,col,tt,t0+0.2)
            n=txt(f'%{round(pct*eo3(prog(tt,t0+0.2,t0+1.4)))}',A(78),WHITE,'mm'); paste_a(lay,n,(cx-n.width//2,cy-n.height//2),p)
            lg=BLC if k==0 else ELF; lgr=fit(lg,90 if k==0 else 110)
            paste_a(lay,lgr,(cx-lgr.width//2,cy-250+int((1-p)*20)),p)
            r1=txt(ratio+' İSABETLİ PAS',M(30,'ExtraBold'),WHITE,'mm'); r2=txt(f'{mac} MAÇ',M(28,'ExtraBold'),GREY,'mm')
            paste_a(lay,r1,(cx-r1.width//2,cy+215),p); paste_a(lay,r2,(cx-r2.width//2,cy+262),p)
        fr.alpha_composite(alpha(lay,a) if a<1 else lay)
    ImageDraw.Draw(fr).text((W-60,H-40),'SEFER İPÇİ',font=A(26),fill=(255,255,255,70),anchor='rm')
    k=min(prog(t,0,0.3),1-prog(t,D-0.4,D)); 
    return Image.blend(Image.new('RGBA',(W,H),(0,0,0,255)),fr,k)
if __name__=='__main__':
    if len(sys.argv)>1:
        for tt in (3.5,8.5,13.0): render(tt,int(tt*30)).convert('RGB').save(f'{TMP}mz_{tt}.jpg',quality=88)
    else: encode(CIKTI+'Maza_Oyuncu_Karti.mp4',int(D*FPS),render)
