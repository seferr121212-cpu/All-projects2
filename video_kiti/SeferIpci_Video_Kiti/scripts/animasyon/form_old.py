import sys as _s, os as _o; _s.path.insert(0,_o.path.join(_o.path.dirname(_o.path.abspath(__file__)),'..','..')); from config import *
import sys
from common import *
bjk_l,lev_l=load_logos()
LEVB=fit(lev_l,150); LEVS=fit(lev_l,56)
bg=BG()
RED=(227,34,33); WHITE=(245,245,245); YEL=(255,214,0); GREY=(150,150,156); GREEN=(34,197,94); LRED=(239,68,68)
MATCHES=[ # home,away,hs,as,result,opp_abbr, lev_home
 ('TSG','LEV',3,0,'L','TSG'),
 ('LEV','VFB',2,4,'L','VFB'),
 ('KÖL','LEV',1,2,'W','KÖL'),
 ('LEV','SCP',4,0,'W','SCP'),
 ('BVB','LEV',1,2,'W','BVB'),
]
EXTRA=load_extra()
def chip(ab,size=64):
    im=Image.new('RGBA',(size,size),(0,0,0,0)); d=ImageDraw.Draw(im)
    if ab=='TSG':
        l=fit(EXTRA['TSG'],size); im.alpha_composite(l,((size-l.width)//2,(size-l.height)//2)); return im
    if ab=='LEV':
        l=fit(lev_l,size); im.alpha_composite(l,((size-l.width)//2,(size-l.height)//2)); return im
    d.ellipse((2,2,size-3,size-3),fill=(44,44,50,255),outline=(95,95,104,255),width=3)
    d.text((size//2,size//2+1),ab,font=A(20 if len(ab)>3 else 24),fill=(205,205,210),anchor='mm'); return im
CW,CH=212,300
def match_card(m,focus):
    h,a,hs,as_,res,opp=m
    im=Image.new('RGBA',(CW,CH),(0,0,0,0)); d=ImageDraw.Draw(im)
    col=GREEN if res=='W' else LRED
    d.rounded_rectangle((0,0,CW-1,CH-1),18,fill=(26,26,30,255),outline=(col+(255,)) if focus else (58,58,64,255),width=4 if focus else 2)
    # top pill
    d.rounded_rectangle((CW//2-46,16,CW//2+46,52),18,fill=col+(255,))
    d.text((CW//2,35),'GALİBİYET' if res=='W' else 'YENİLGİ',font=M(15,'ExtraBold'),fill=(255,255,255),anchor='mm')
    im.alpha_composite(chip(h,64),(18,78)); im.alpha_composite(chip(a,64),(CW-82,78))
    d.text((CW//2,206),f'{hs} – {as_}',font=A(54),fill=WHITE,anchor='mm')
    d.text((CW//2,262),'EV SAHİBİ' if h=='LEV' else 'DEPLASMAN',font=M(15,'ExtraBold'),fill=GREY,anchor='mm')
    return im
CARDS=[match_card(m,i>=2) for i,m in enumerate(MATCHES)]
def tag(text):
    f=A(40); bb=f.getbbox(text); tw=bb[2]-bb[0]
    im=Image.new('RGBA',(tw+60,64),(0,0,0,0)); d=ImageDraw.Draw(im)
    d.rounded_rectangle((0,0,tw+59,63),10,fill=YEL+(255,)); d.text(((tw+60)//2,33),text,font=f,fill=(10,10,10),anchor='mm'); return im
TAG=tag('FORM DURUMU · BUNDESLİGA')
def title():
    im=Image.new('RGBA',(900,130),(0,0,0,0)); d=ImageDraw.Draw(im)
    d.text((6,70),'LEVERKUSEN',font=A(104),fill=(0,0,0,150),anchor='lm'); d.text((0,64),'LEVERKUSEN',font=A(104),fill=WHITE,anchor='lm'); return im
TITLE=title()
def left_card(t):
    w,h=500,640
    im=Image.new('RGBA',(w,h),(0,0,0,0)); d=ImageDraw.Draw(im)
    g=np.zeros((h,w,4),np.uint8); tt=np.linspace(0,1,h)[:,None,None]
    g[...,:3]=(np.array([40,40,46])*(1-tt)+np.array([18,18,21])*tt).astype(np.uint8); g[...,3]=255
    im.paste(Image.fromarray(g),(0,0),rr_mask(w,h,26))
    d.rounded_rectangle((0,0,w-1,h-1),26,outline=(70,70,78,255),width=2)
    # red top accent
    d.rounded_rectangle((40,34,w-40,42),4,fill=RED+(255,))
    im.alpha_composite(LEVB,((w-LEVB.width)//2,90))
    d.text((w//2,330),'TEKNİK DİREKTÖR',font=M(22,'ExtraBold'),fill=GREY,anchor='mm')
    d.text((w//2,395),'MARTINEZ',font=A(78),fill=WHITE,anchor='mm')
    d.rounded_rectangle((120,450,w-120,455),3,fill=RED+(255,))
    d.text((w//2,520),'BUNDESLİGA',font=M(22,'ExtraBold'),fill=GREY,anchor='mm')
    return im
LC=left_card(0)
def render(t,f):
    fr=bg.frame(f); d=ImageDraw.Draw(fr)
    pt=eo3(prog(t,0,0.7)); paste_a(fr,TITLE,(150,34-int((1-pt)*40)),pt)
    pt2=eo3(prog(t,0.25,0.9)); paste_a(fr,TAG,(154,168+int((1-pt2)*20)),pt2)
    # left card
    lp=eo3(prog(t,0.5,1.3)); paste_a(fr,LC,(150-int((1-lp)*300),300),lp)
    # card dynamic: matches count
    ca=eo3(prog(t,1.2,1.8))
    if ca>0.01:
        lay=Image.new('RGBA',(500,120),(0,0,0,0)); ld=ImageDraw.Draw(lay)
        cn=round(11*eo3(prog(t,1.2,2.2)))
        ld.text((250,60),f'{cn} MAÇ',font=A(64),fill=WHITE,anchor='mm')
        paste_a(fr,lay,(150-int((1-lp)*300),300+535),ca)
    # stats right top
    labs=[('GALİBİYET',7,GREEN),('BERABERLİK',1,(200,200,205)),('MAĞLUBİYET',3,LRED)]
    for k,(lab,v,col) in enumerate(labs):
        s=1.4+0.25*k; ap=eo3(prog(t,s,s+0.5))
        if ap<=0.01: continue
        x=720+k*360; y=300
        lay=Image.new('RGBA',(340,230),(0,0,0,0)); ld=ImageDraw.Draw(lay)
        ld.rounded_rectangle((0,0,339,229),20,fill=(26,26,30,255),outline=(58,58,64,255),width=2)
        ld.rounded_rectangle((26,24,26+60,30),3,fill=col+(255,))
        cv=round(v*eo3(prog(t,s+0.2,s+1.1)))
        ld.text((170,115),str(cv),font=A(120),fill=col,anchor='mm')
        ld.text((170,198),lab,font=M(22,'ExtraBold'),fill=GREY,anchor='mm')
        paste_a(fr,lay,(x,y+int((1-ap)*40)),ap)
    # points/rank strip
    sp=eo3(prog(t,2.4,3.0))
    if sp>0.01:
        lay=Image.new('RGBA',(1080,96),(0,0,0,0)); ld=ImageDraw.Draw(lay)
        ld.rounded_rectangle((0,0,1079,95),20,fill=(26,26,30,255),outline=(58,58,64,255),width=2)
        pv=round(22*eo3(prog(t,2.5,3.4))); rv=round(5*eo3(prog(t,2.5,3.2)))
        ld.text((150,50),str(pv),font=A(64),fill=WHITE,anchor='mm'); ld.text((240,52),'PUAN',font=M(24,'ExtraBold'),fill=GREY,anchor='lm')
        ld.text((620,50),f'{rv}.',font=A(64),fill=YEL,anchor='mm'); ld.text((680,52),'SIRA',font=M(24,'ExtraBold'),fill=GREY,anchor='lm')
        paste_a(fr,lay,(720,556),sp)
    # SON 5 label
    lp5=eo3(prog(t,3.2,3.8))
    if lp5>0.01:
        lay=Image.new('RGBA',(400,40),(0,0,0,0)); ImageDraw.Draw(lay).text((0,20),'SON 5 MAÇ',font=M(24,'ExtraBold'),fill=GREY,anchor='lm')
        paste_a(fr,lay,(720,646),lp5)
    # match cards
    for i,c in enumerate(CARDS):
        s=3.5+0.3*i; ap=eo3(prog(t,s,s+0.6))
        if ap<=0.01: continue
        x=720+i*(CW+14)-(0)
        paste_a(fr,c,(x,720+int((1-ap)*60)),ap) if False else None
    # reposition: cards need 5*212+4*14=1116 -> start x=720 reaches 1836 ok; y 720..1020
    for i,c in enumerate(CARDS):
        s=3.5+0.3*i; ap=eo3(prog(t,s,s+0.6))
        if ap<=0.01: continue
        x=720+i*(CW+14); y=690+int((1-ap)*60)
        cc=c
        paste_a(fr,cc,(x,y),ap)
    # streak bracket
    bp=eo3(prog(t,5.8,6.6))
    if bp>0.01:
        x1=720+2*(CW+14); x2=720+5*(CW+14)-14; wbar=int((x2-x1)*bp)
        d=ImageDraw.Draw(fr); d.rounded_rectangle((x1,1004,x1+wbar,1012),4,fill=YEL)
    tp=eo3(prog(t,6.4,7.0))
    if tp>0.01:
        lay=Image.new('RGBA',(900,70),(0,0,0,0)); ImageDraw.Draw(lay).text((450,35),'3 MAÇLIK GALİBİYET SERİSİ',font=A(46),fill=YEL+(255,),anchor='mm')
        paste_a(fr,lay,(x1+(x2-x1)//2-450,1012-int((1-tp)*20)),tp)
    d=ImageDraw.Draw(fr); d.text((W-60,60),'SEFER İPÇİ',font=A(26),fill=(255,255,255,90),anchor='rm')
    fo=prog(t,9.3,10.0)
    if fo>0: fr.alpha_composite(Image.new('RGBA',(W,H),(0,0,0,int(255*fo))))
    return fr
if __name__=='__main__':
    if len(sys.argv)>1:
        for tt in [2.0,3.2,5.0,7.5]:
            render(tt,int(tt*30)).convert('RGB').save(f'{TMP}g_{tt}.jpg',quality=88)
    else:
        encode(CIKTI+'Leverkusen_Form_Karti.mp4',int(10.0*FPS),render)
