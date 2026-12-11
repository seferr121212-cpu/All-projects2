import sys as _s, os as _o; _s.path.insert(0,_o.path.join(_o.path.dirname(_o.path.abspath(__file__)),'..','..')); from config import *
import sys
from common import *
bjk_l,lev_l=load_logos(); bg=BG()
RED=(227,34,33); WHITE=(245,245,245); YEL=(255,214,0); GREY=(150,150,156); GREEN=(34,197,94); LRED=(239,68,68); DG=(130,130,138)
def black_to_alpha(img):
    a=np.array(img.convert('RGB')).astype(np.float32); al=np.clip(a.max(axis=2)*3.2,0,255)
    return Image.fromarray(np.dstack([a.astype(np.uint8),al.astype(np.uint8)]))
ELL=fit(black_to_alpha(Image.open(GIRDILER+'7c8e5be1-image.png')),230)
ELS=fit(black_to_alpha(Image.open(GIRDILER+'7c8e5be1-image.png')),60)
BL=Image.open(GIRDILER+'0ac053f9-image.png').convert('RGB')
BL=BL.crop(ImageChops.invert(BL.convert('L')).point(lambda v:255 if v>30 else 0).getbbox()); BL=fit(BL,170)
_c=Image.new('RGBA',(BL.width+36,BL.height+36),(0,0,0,0)); _c.paste((255,255,255,255),(0,0,_c.width,_c.height),rr_mask(_c.width,_c.height,22)); _c.paste(BL.convert('RGBA'),(18,18)); BLL=_c
LEV=fit(lev_l,84)
ROWS=[(1,'BAYERN','FCB',12,7,5,0,'+21','31:10',26,'DWDDW'),
 (2,'LEVERKUSEN','LEV',12,8,1,3,'+10','29:19',25,'LWWWW'),
 (3,'FREIBURG','SCF',12,7,3,2,'+11','24:13',24,'WWWDD'),
 (4,'DORTMUND','BVB',11,7,3,1,'+9','18:9',24,'WDWWL'),
 (5,'LEIPZIG','RBL',12,7,1,4,'+16','35:19',22,'WWWDL'),
 (6,'BREMEN','SVW',12,5,4,3,'+5','25:20',19,'WLWDL')]
CHIPC={'FCB':((220,5,40),(255,255,255)),'SCF':((20,20,20),(235,30,40)),'BVB':((253,225,0),(10,10,10)),'RBL':((220,30,50),(255,255,255)),'SVW':((28,150,60),(255,255,255))}
ZONE={1:(60,120,255),2:(60,120,255),3:(60,120,255),4:(60,120,255),5:(255,140,20),6:(34,197,94)}
RW,RH,GAP,X0,Y0=1620,100,8,150,300
COLS={'O':700,'G':770,'B':840,'M':910,'AV':1010,'GLS':1130}; FORMX=1260; FDX=38; PX=1560
def make_row(r):
    rank,name,ab,*rest=r
    im=Image.new('RGBA',(RW,RH),(0,0,0,0)); d=ImageDraw.Draw(im)
    grad=np.zeros((RH,RW,4),np.uint8); t=np.linspace(0,1,RW)[None,:,None]
    grad[...,:3]=(np.array([34,34,38])*(1-t)+np.array([20,20,23])*t).astype(np.uint8); grad[...,3]=255
    im.paste(Image.fromarray(grad),(0,0),rr_mask(RW,RH,16)); d.rounded_rectangle((0,0,RW-1,RH-1),16,outline=(58,58,64,255),width=2)
    d.rounded_rectangle((10,14,18,RH-15),4,fill=ZONE[rank]+(255,))
    d.text((60,RH//2+1),str(rank),font=A(46),fill=(235,235,238),anchor='mm')
    cx,cy=145,RH//2
    if ab=='LEV': im.alpha_composite(LEV,(cx-LEV.width//2,cy-LEV.height//2))
    else:
        bgc,fg=CHIPC[ab]; d.ellipse((cx-36,cy-36,cx+36,cy+36),fill=bgc+(255,),outline=(255,255,255,200),width=3); d.text((cx,cy+1),ab,font=A(28),fill=fg,anchor='mm')
    d.text((215,RH//2+1),name,font=A(46),fill=WHITE,anchor='lm')
    for k,v in zip(['O','G','B','M','AV','GLS'],[rest[0],rest[1],rest[2],rest[3],rest[4],rest[5]]):
        d.text((COLS[k],RH//2+1),str(v),font=A(38),fill=(205,205,210),anchor='mm')
    return im
ROWIMG=[make_row(r) for r in ROWS]
def outline(col):
    pad=40; im=Image.new('RGBA',(RW+2*pad,RH+2*pad),(0,0,0,0)); d=ImageDraw.Draw(im); d.rounded_rectangle((pad,pad,pad+RW-1,pad+RH-1),16,outline=col+(255,),width=7)
    g=im.filter(ImageFilter.GaussianBlur(14)); out=Image.alpha_composite(g,g); ImageDraw.Draw(out).rounded_rectangle((pad,pad,pad+RW-1,pad+RH-1),16,outline=col+(255,),width=4); return out,pad
OUTL=outline(RED); RMASK=rr_mask(RW,RH,16)
def glyph(d,cx,cy,rad,ch):
    col={'W':GREEN,'D':DG,'L':LRED}[ch]; d.ellipse((cx-rad,cy-rad,cx+rad,cy+rad),fill=col); s=rad*0.45; w=max(2,int(rad*0.22))
    if ch=='W': d.line([(cx-s,cy),(cx-s*0.2,cy+s*0.75),(cx+s,cy-s*0.7)],fill=(255,255,255),width=w,joint='curve')
    elif ch=='D': d.line([(cx-s,cy),(cx+s,cy)],fill=(255,255,255),width=w)
    else: d.line([(cx-s*0.8,cy-s*0.8),(cx+s*0.8,cy+s*0.8)],fill=(255,255,255),width=w); d.line([(cx-s*0.8,cy+s*0.8),(cx+s*0.8,cy-s*0.8)],fill=(255,255,255),width=w)
def dyn_row(i,t):
    r=ROWS[i]; im=ROWIMG[i].copy(); d=ImageDraw.Draw(im)
    gb=eo3(prog(t,2.7+0.07*i,3.5+0.07*i)); bw=int((RW-40)*r[9]/26*gb)
    if bw>2: im.paste(Image.new('RGBA',(bw,6),(RED if i==1 else (255,255,255))+((255 if i==1 else 90),)),(20,RH-11),rr_mask(bw,6,3))
    pv=round(r[9]*eo3(prog(t,2.4,3.4))); d.text((PX,RH//2+1),str(pv),font=A(60),fill=WHITE,anchor='mm')
    for j,ch in enumerate(r[10]):
        sc=back(prog(t,2.5+0.07*i+0.05*j,2.85+0.07*i+0.05*j))
        if sc>0.05: glyph(d,FORMX+j*FDX,RH//2,int(14*sc),ch)
    return im
def header():
    im=Image.new('RGBA',(RW,40),(0,0,0,0)); d=ImageDraw.Draw(im)
    for k,v in {'O':'O','G':'G','B':'B','M':'M','AV':'AV','GLS':'A:Y'}.items(): d.text((COLS[k],22),v,font=M(22,'ExtraBold'),fill=GREY,anchor='mm')
    d.text((215,22),'TAKIM',font=M(22,'ExtraBold'),fill=GREY,anchor='lm'); d.text((FORMX+2*FDX,22),'SON 5',font=M(22,'ExtraBold'),fill=GREY,anchor='mm'); d.text((PX,22),'P',font=M(22,'ExtraBold'),fill=GREY,anchor='mm'); return im
HDR=header()
def tagimg(text,col=YEL,fg=(10,10,10)):
    f=A(40); bb=f.getbbox(text); tw=bb[2]-bb[0]; im=Image.new('RGBA',(tw+60,64),(0,0,0,0)); d=ImageDraw.Draw(im)
    d.rounded_rectangle((0,0,tw+59,63),10,fill=col+(255,)); d.text(((tw+60)//2,33),text,font=f,fill=fg,anchor='mm'); return im
TAG=tagimg('12. HAFTA SONU'); CHIP=tagimg('ZİRVEYE 1 PUAN',RED,(255,255,255))
TITLE=Image.new('RGBA',(900,130),(0,0,0,0)); _d=ImageDraw.Draw(TITLE); _d.text((6,70),'BUNDESLIGA',font=A(104),fill=(0,0,0,150),anchor='lm'); _d.text((0,64),'BUNDESLIGA',font=A(104),fill=WHITE,anchor='lm')
D=11.0
def render(t,f):
    fr=bg.frame(f); d=ImageDraw.Draw(fr)
    pt=eo3(prog(t,0,0.7)); paste_a(fr,TITLE,(X0,34-int((1-pt)*40)),pt)
    paste_a(fr,BLL,(W-90-BLL.width,20-int((1-pt)*30)),pt)
    pt2=eo3(prog(t,0.25,0.9)); paste_a(fr,TAG,(X0+4,168+int((1-pt2)*20)),pt2)
    cp=prog(t,5.2,5.7)
    if cp>0:
        sc=max(0.01,back(cp)); c=CHIP.resize((max(1,int(CHIP.width*sc)),max(1,int(CHIP.height*sc))),Image.LANCZOS); paste_a(fr,c,(X0+4+TAG.width+30,168),clamp(cp*3))
    paste_a(fr,HDR,(X0,Y0-48),eo3(prog(t,0.7,1.3)))
    for i in range(6):
        pe=eo3(prog(t,0.5+0.14*i,1.2+0.14*i)); y=Y0+i*(RH+GAP); row=dyn_row(i,t)
        if i==1:
            sp=prog(t,4.0,4.9)
            if 0<sp<1:
                xs=lerp(-300,RW+200,eio(sp)); xx=np.arange(RW)[None,:].astype(np.float32); yy=np.arange(RH)[:,None].astype(np.float32)
                a=(np.clip(1-np.abs((xx-(xs+yy*0.8))/110),0,1)*150).astype(np.uint8); sh=Image.new('RGBA',(RW,RH),(255,255,255,0)); sh.putalpha(Image.fromarray(a)); sh.putalpha(ImageChops.multiply(sh.split()[3],RMASK)); row.alpha_composite(sh)
        paste_a(fr,row,(X0-(1-pe)*420,y),pe)
        if i==1:
            o,pad=OUTL; paste_a(fr,o,(X0-pad,y-pad),eio(prog(t,3.9,4.5)))
    # legend
    lg=eo3(prog(t,3.6,4.3))
    if lg>0.01:
        lay=Image.new('RGBA',(W,60),(0,0,0,0)); ld=ImageDraw.Draw(lay); x=X0
        for col,txt in [((60,120,255),'ŞAMPİYONLAR LİGİ'),((255,140,20),'AVRUPA LİGİ'),((34,197,94),'KONFERANS LİGİ ELEMELERİ')]:
            ld.rounded_rectangle((x,20,x+10,44),4,fill=col+(255,)); x+=22
            if txt=='AVRUPA LİGİ':
                lay.alpha_composite(ELS,(x-6,0)); x+=ELS.width-8
            ld.text((x,32),txt,font=M(22,'ExtraBold'),fill=(190,190,196,255),anchor='lm'); x+=int(ld.textlength(txt,font=M(22,'ExtraBold')))+50
        a=lay.split()[3].point(lambda v:int(v*lg)); lay.putalpha(a); fr.alpha_composite(lay,(0,Y0+6*(RH+GAP)+4))
    ImageDraw.Draw(fr).text((W-60,H-40),'SEFER İPÇİ',font=A(26),fill=(255,255,255,70),anchor='rm')
    # focus stats strip
    sp=eo3(prog(t,6.0,6.7))
    if sp>0.01:
        lay=Image.new('RGBA',(W,90),(0,0,0,0)); ld=ImageDraw.Draw(lay)
        ld.text((W//2,45),'LEVERKUSEN: 8 GALİBİYET · 29 ATILAN GOL · SON 4 MAÇTA 4 GALİBİYET',font=A(40),fill=YEL+(255,),anchor='mm')
        a=lay.split()[3].point(lambda v:int(v*sp)); lay.putalpha(a); fr.alpha_composite(lay,(0,1000-int((1-sp)*20)))
    fo=prog(t,D-0.7,D)
    if fo>0: fr.alpha_composite(Image.new('RGBA',(W,H),(0,0,0,int(255*fo))))
    return fr
if __name__=='__main__':
    if len(sys.argv)>1:
        for tt in (3.2,7.5): render(tt,int(tt*30)).convert('RGB').save(f'{TMP}bl_{tt}.jpg',quality=88)
    else: encode(CIKTI+'Bundesliga_Siralama.mp4',int(D*FPS),render)
