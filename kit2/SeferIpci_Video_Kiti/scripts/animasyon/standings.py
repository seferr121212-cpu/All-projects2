import sys as _s, os as _o; _s.path.insert(0,_o.path.join(_o.path.dirname(_o.path.abspath(__file__)),'..','..')); from config import *
import sys
from common import *
bjk_l,lev_l=load_logos()
BJK=fit(bjk_l,64); LEV=fit(lev_l,70)
EXTRA=load_extra()
EX2=load_extra2()
XL={'JUV':fit(EXTRA['JUV'],60),'BEN':fit(EXTRA['BEN'],64),'BOU':fit(EX2['BOU'],64),'FTC':fit(EX2['FTC'],62),'USG':fit(EX2['USG'],64),'NEC':fit(EX2['NEC'],62)}
bg=BG()
def black_to_alpha(img):
    a=np.array(img.convert('RGB')).astype(np.float32); al=np.clip(a.max(axis=2)*3.2,0,255)
    return Image.fromarray(np.dstack([a.astype(np.uint8),al.astype(np.uint8)]))
ELL=fit(black_to_alpha(Image.open(GIRDILER+'7c8e5be1-image.png')),230)
ROWS=[ # rank,name,abbr,P,W,D,L,GF,GA,GD,PTS,form
 (1,'BOURNEMOUTH','BOU',5,5,0,0,13,3,'+10',15,'WWWWW'),
 (2,'JUVENTUS','JUV',5,4,1,0,15,5,'+10',13,'WWDWW'),
 (3,'FERENCVÁROS','FTC',5,4,1,0,11,3,'+8',13,'WWWWD'),
 (4,'LEVERKUSEN','LEV',5,4,0,1,10,1,'+9',12,'WWWLW'),
 (5,'BENFICA','BEN',5,4,0,1,13,7,'+6',12,'WWWWL'),
 (6,'UNION SG','USG',5,3,2,0,12,4,'+8',11,'WDWWD'),
 (7,'BEŞİKTAŞ','BJK',5,3,1,1,13,9,'+4',10,'WWDLW'),
 (8,'NEC','NEC',5,3,1,1,11,10,'+1',10,'LDWWW'),
]
RW,RH,GAP,X0,Y0=1620,80,6,150,292
COLS={'O':720,'G':800,'B':880,'M':960,'A':1070,'Y':1150,'AV':1240,'P':1360}
FORMX=1450;FDX=34
RED=(227,34,33); WHITE=(245,245,245); YEL=(255,214,0); GREY=(150,150,156)
GREEN=(34,197,94); LRED=(239,68,68); DG=(130,130,138)
def make_row(r):
    rank,name,ab,*_=r
    im=Image.new('RGBA',(RW,RH),(0,0,0,0))
    d=ImageDraw.Draw(im)
    grad=np.zeros((RH,RW,4),np.uint8)
    t=np.linspace(0,1,RW)[None,:,None]
    c0=np.array([34,34,38]);c1=np.array([20,20,23])
    grad[...,:3]=(c0*(1-t)+c1*t).astype(np.uint8); grad[...,3]=255
    g=Image.fromarray(grad); m=rr_mask(RW,RH,16); im.paste(g,(0,0),m)
    d.rounded_rectangle((0,0,RW-1,RH-1),16,outline=(58,58,64,255),width=2)
    d.rounded_rectangle((10,12,16,RH-13),3,fill=(255,255,255,70))
    d.text((52,RH//2+1),str(rank),font=A(40),fill=(235,235,238),anchor='mm')
    cx,cy=130,RH//2
    if ab=='BJK':
        ring=Image.new('RGBA',(68,68),(0,0,0,0)); ImageDraw.Draw(ring).ellipse((0,0,67,67),fill=(255,255,255,255))
        im.alpha_composite(ring,(cx-34,cy-34)); im.alpha_composite(BJK,(cx-32,cy-32))
    elif ab=='LEV':
        im.alpha_composite(LEV,(cx-LEV.width//2,cy-LEV.height//2))
    elif ab in XL:
        l=XL[ab]; ring=Image.new('RGBA',(l.width+8,l.height+8),(0,0,0,0)); ImageDraw.Draw(ring).ellipse((0,0,l.width+7,l.height+7),fill=(255,255,255,255)) if ab=='BEN' else None
        im.alpha_composite(l,(cx-l.width//2,cy-l.height//2))
    else:
        d.ellipse((cx-30,cy-30,cx+30,cy+30),fill=(44,44,50,255),outline=(95,95,104,255),width=3)
        d.text((cx,cy+1),ab,font=A(22),fill=(200,200,206),anchor='mm')
    d.text((190,RH//2+1),name,font=A(38),fill=WHITE,anchor='lm')
    for k,v in zip(['O','G','B','M','A','Y'],r[3:9]):
        d.text((COLS[k],RH//2+1),str(v),font=A(34),fill=(205,205,210),anchor='mm')
    d.text((COLS['AV'],RH//2+1),r[9],font=A(34),fill=(205,205,210),anchor='mm')
    return im
ROWIMG=[make_row(r) for r in ROWS]
def outline_img(col):
    pad=40
    im=Image.new('RGBA',(RW+2*pad,RH+2*pad),(0,0,0,0))
    d=ImageDraw.Draw(im); d.rounded_rectangle((pad,pad,pad+RW-1,pad+RH-1),16,outline=col+(255,),width=7)
    glow=im.filter(ImageFilter.GaussianBlur(14))
    glow=Image.eval(glow,lambda v:v)
    out=Image.alpha_composite(glow,glow)
    d2=ImageDraw.Draw(out); d2.rounded_rectangle((pad,pad,pad+RW-1,pad+RH-1),16,outline=col+(255,),width=4)
    return out,pad
OUT={3:outline_img(RED),6:outline_img(WHITE)}
RMASK=rr_mask(RW,RH,16)
def glyph(d,cx,cy,rad,ch):
    col={'W':GREEN,'D':DG,'L':LRED}[ch]
    d.ellipse((cx-rad,cy-rad,cx+rad,cy+rad),fill=col)
    s=rad*0.45; w=max(2,int(rad*0.22))
    if ch=='W': d.line([(cx-s,cy),(cx-s*0.2,cy+s*0.75),(cx+s,cy-s*0.7)],fill=(255,255,255),width=w,joint='curve')
    elif ch=='D': d.line([(cx-s,cy),(cx+s,cy)],fill=(255,255,255),width=w)
    else:
        d.line([(cx-s*0.8,cy-s*0.8),(cx+s*0.8,cy+s*0.8)],fill=(255,255,255),width=w)
        d.line([(cx-s*0.8,cy+s*0.8),(cx+s*0.8,cy-s*0.8)],fill=(255,255,255),width=w)
def dyn_row(i,t):
    r=ROWS[i]; im=ROWIMG[i].copy(); d=ImageDraw.Draw(im)
    # points bar
    gb=eo3(prog(t,2.7+0.06*i,3.5+0.06*i))
    col=RED if i==3 else (WHITE if i==6 else (255,255,255))
    bw=int((RW-36)*r[10]/15*gb)
    if bw>2:
        bar=Image.new('RGBA',(bw,6),col+((255 if i in(3,6) else 90),)); m=rr_mask(bw,6,3)
        im.paste(bar,(18,RH-11),m)
    # points
    pv=round(r[10]*eo3(prog(t,2.4,3.4)))
    d.text((COLS['P'],RH//2+1),str(pv),font=A(52),fill=WHITE,anchor='mm')
    # form dots
    for j,ch in enumerate(r[11]):
        st=2.5+0.07*i+0.05*j
        sc=back(prog(t,st,st+0.35))
        if sc>0.05: glyph(d,FORMX+j*FDX,RH//2,int(13*sc),ch)
    return im
def header(t):
    im=Image.new('RGBA',(RW,40),(0,0,0,0)); d=ImageDraw.Draw(im)
    lab={'O':'O','G':'G','B':'B','M':'M','A':'A','Y':'Y','AV':'AV','P':'P'}
    for k,v in lab.items(): d.text((COLS[k],22),v,font=M(22,'ExtraBold'),fill=GREY,anchor='mm')
    d.text((190,22),'TAKIM',font=M(22,'ExtraBold'),fill=GREY,anchor='lm')
    d.text((FORMX+2*FDX,22),'SON 5',font=M(22,'ExtraBold'),fill=GREY,anchor='mm')
    return im
HDR=header(0)
def tag_img(text,w=None):
    f=A(40); bb=f.getbbox(text); tw=bb[2]-bb[0]
    im=Image.new('RGBA',(tw+60,64),(0,0,0,0)); d=ImageDraw.Draw(im)
    d.rounded_rectangle((0,0,tw+59,63),10,fill=YEL+(255,))
    d.text(((tw+60)//2,33),text,font=f,fill=(10,10,10),anchor='mm')
    return im
TAG1=tag_img('LİG AŞAMASI · 5. HAFTA SONU'); TAG2=tag_img('4. SIRA vs 7. SIRA · FARK NEREDE?')
def title_img():
    im=Image.new('RGBA',(900,130),(0,0,0,0)); d=ImageDraw.Draw(im)
    d.text((6,70),'AVRUPA LİGİ',font=A(104),fill=(0,0,0,150),anchor='lm')
    d.text((0,64),'AVRUPA LİGİ',font=A(104),fill=WHITE,anchor='lm')
    return im
TITLE=title_img()
def chip_img():
    t='2 PUAN FARK'; f=A(40); bb=f.getbbox(t); tw=bb[2]-bb[0]
    im=Image.new('RGBA',(tw+110,64),(0,0,0,0)); d=ImageDraw.Draw(im)
    d.rounded_rectangle((0,0,im.width-1,63),32,fill=YEL+(255,))
    d.text((im.width//2+12,33),t,font=f,fill=(10,10,10),anchor='mm')
    # arrow up-down glyph
    d.polygon([(30,38),(46,38),(38,24)],fill=(10,10,10)); d.polygon([(30,42),(46,42),(38,56)],fill=(10,10,10))
    return im
CHIP=chip_img()
LEVS=fit(lev_l,54); BJKS=fit(bjk_l,54)
STATS=[('ATILAN GOL',10,13,'hi'),('YENİLEN GOL',1,9,'lo'),('AVERAJ',9,4,'hi')]
BARMAX=520
def render(t,f):
    fr=bg.frame(f); d=ImageDraw.Draw(fr)
    # title
    pt=eo3(prog(t,0.0,0.7))
    paste_a(fr,TITLE,(X0,34-int((1-pt)*40)),pt)
    paste_a(fr,ELL,(W-90-ELL.width,10-int((1-pt)*30)),pt)
    sw=eio(prog(t,5.4,6.2))
    pt2=eo3(prog(t,0.25,0.9))
    paste_a(fr,TAG1,(X0+4,168+int((1-pt2)*20)),pt2*(1-sw))
    paste_a(fr,TAG2,(X0+4,168+int((1-sw)*20)),sw)
    # header & footer
    ha=eo3(prog(t,0.7,1.3))*(1-sw)
    paste_a(fr,HDR,(X0,Y0-48),ha)
    if ha>0.01:
        pass
    # rows
    order=[0,1,2,4,5,7,3,6]
    for i in order:
        pe=eo3(prog(t,0.5+0.14*i,1.2+0.14*i))
        xo=-(1-pe)*420; al=pe
        y=Y0+i*(RH+GAP)
        focus=i in (3,6)
        if not focus:
            al*=1-0.8*eio(prog(t,4.0,4.6))
            ps=eio(prog(t,5.4,6.2))
            al*=1-ps; xo+=(1 if i%2 else -1)*ps*420
        else:
            fy=eio(prog(t,5.4,6.5))
            y=lerp(y,{3:352,6:512}[i],fy)
        row=dyn_row(i,t)
        # shine sweep
        if focus:
            k=0 if i==3 else 1
            s0=4.1+0.4*k; sp=prog(t,s0,s0+0.8)
            if 0<sp<1:
                xs=lerp(-300,RW+200,eio(sp))
                xx=np.arange(RW)[None,:].astype(np.float32); yy=np.arange(RH)[:,None].astype(np.float32)
                band=np.clip(1-np.abs((xx-(xs+yy*0.8))/110),0,1)
                a=(band*150).astype(np.uint8)
                sh=Image.new('RGBA',(RW,RH),(255,255,255,0)); sh.putalpha(Image.fromarray(a))
                sh.putalpha(ImageChops.multiply(sh.split()[3],RMASK))
                row.alpha_composite(sh)
        paste_a(fr,row,(X0+xo,y),al)
        if focus:
            k=0 if i==3 else 1
            oa=eio(prog(t,4.0+0.4*k,4.6+0.4*k))
            img,pad=OUT[i]
            paste_a(fr,img,(X0+xo-pad,y-pad),oa)
    # footer note
    fa=eo3(prog(t,3.6,4.2))*(1-sw)
    if fa>0.01:
        d=ImageDraw.Draw(fr)
        d.text((X0,Y0+8*(RH+GAP)+14),'İLK 8 TAKIM DOĞRUDAN SON 16\'YA KALIR',font=M(22,'ExtraBold'),fill=(150,150,156,int(255*fa)),anchor='lm')
    # chip
    cp=prog(t,6.7,7.1)
    if cp>0:
        sc=max(0.01,back(cp)); c=CHIP.resize((max(1,int(CHIP.width*sc)),max(1,int(CHIP.height*sc))),Image.LANCZOS)
        paste_a(fr,c,(X0+RW//2-c.width//2,470-c.height//2+2),clamp(cp*3))
    # stats
    d=ImageDraw.Draw(fr)
    hp=eo3(prog(t,7.1,7.6))
    if hp>0.01:
        cx=X0+RW//2
        lv=Image.new('RGBA',(10,10)); 
        paste_a(fr,LEVS,(cx-340-LEVS.width//2,630),hp)
        paste_a(fr,BJKS,(cx+340-BJKS.width//2,630-0),hp)
        ImageDraw.Draw(fr)
    for k,(lab,lv_,bv,mode) in enumerate(STATS):
        s=7.5+0.55*k; ap=eo3(prog(t,s,s+0.5)); 
        if ap<=0.01: continue
        y=712+k*92; cx=X0+RW//2
        gr=eo3(prog(t,s+0.25,s+1.1))
        mx=max(lv_,bv)
        lw=int(BARMAX*lv_/mx*gr); bw=int(BARMAX*bv_/mx*gr) if False else int(BARMAX*bv/mx*gr)
        lbetter=(lv_>bv) if mode=='hi' else (lv_<bv)
        la=1.0 if lbetter else 0.45; ba=0.45 if lbetter else 1.0
        layer=Image.new('RGBA',(W,H),(0,0,0,0)); ld=ImageDraw.Draw(layer)
        ld.text((cx,y),lab,font=M(24,'ExtraBold'),fill=(190,190,196,255),anchor='mm')
        if lw>2: ld.rounded_rectangle((cx-24-lw,y+22,cx-24,y+50),8,fill=RED+(int(255*la),))
        if bw>2: ld.rounded_rectangle((cx+24,y+22,cx+24+bw,y+50),8,fill=WHITE+(int(255*ba),))
        lv_txt=f"+{round(lv_*gr)}" if lab=='AVERAJ' else str(round(lv_*gr))
        bv_txt=f"+{round(bv*gr)}" if lab=='AVERAJ' else str(round(bv*gr))
        ld.text((cx-24-lw-16,y+37),lv_txt,font=A(44),fill=RED+(int(255*(0.6+0.4*la)),) if False else (255,255,255,int(255*(0.55+0.45*la))),anchor='rm')
        ld.text((cx+24+bw+16,y+37),bv_txt,font=A(44),fill=(255,255,255,int(255*(0.55+0.45*ba))),anchor='lm')
        a=layer.split()[3].point(lambda v:int(v*ap)); layer.putalpha(a)
        fr.alpha_composite(layer)
    # tagline
    tp=eo3(prog(t,9.3,9.9))
    if tp>0.01:
        lay=Image.new('RGBA',(W,80),(0,0,0,0)); ld=ImageDraw.Draw(lay)
        ld.text((W//2,40),'SAVUNMA: LEVERKUSEN  ·  HÜCUM: BEŞİKTAŞ',font=A(44),fill=YEL+(255,),anchor='mm')
        paste_a(fr,lay,(0,985-int((1-tp)*24)),tp)
    # watermark
    d=ImageDraw.Draw(fr); d.text((W-60,H-40),'SEFER İPÇİ',font=A(26),fill=(255,255,255,70),anchor='rm')
    # fade out
    fo=prog(t,11.3,12.0)
    if fo>0:
        blk=Image.new('RGBA',(W,H),(0,0,0,int(255*fo))); fr.alpha_composite(blk)
    return fr
if __name__=='__main__':
    if len(sys.argv)>1 and sys.argv[1]=='test':
        for tt in [1.5,3.8,5.0,6.0,7.0,8.4,9.8]:
            render(tt,int(tt*30)).convert('RGB').save(f'{TMP}t_{tt}.jpg',quality=88)
    else:
        encode(CIKTI+'Siralama_Animasyon.mp4',int(12.0*FPS),render)
