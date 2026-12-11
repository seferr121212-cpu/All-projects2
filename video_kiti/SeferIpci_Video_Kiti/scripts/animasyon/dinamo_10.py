import sys as _s, os as _o; _s.path.insert(0,_o.path.join(_o.path.dirname(_o.path.abspath(__file__)),'..','..')); from config import *
import sys
from common import *
from crests import pair,crest
bg=BG()
U=GIRDILER
RED=(227,34,33); WHITE=(245,245,245); YEL=(255,214,0); GREY=(150,150,156)
CX,CY,CW_,CH_=150,168,1620,830
# (file, minute tag, caption, score, ring(cx,cy,rx,ry) or None, pan (x0,y0,x1,y1))
SH=[
 ('3afd93b2',"10'","CEZA SAHASI · KALABALIK",(0,0),(0.665,0.66,0.085,0.17),(0.5,0.55,0.62,0.6)),
 ('6441edd5',"41'","CEZA SAHASI ÖNÜ · TOPLA BULUŞMA",(0,1),(0.28,0.59,0.06,0.10),(0.4,0.5,0.3,0.58)),
 ('e4282a99',"41'","HÜCUM GEÇİŞİ · BOŞ ALAN",(0,1),(0.60,0.76,0.09,0.12),(0.45,0.55,0.62,0.7)),
 ('74e6f220',"45'","ORTA SAHA · GENEL GÖRÜNÜM",(0,1),None,(0.5,0.5,0.55,0.55)),
 ('31d1211e',"45'","ORTA SAHA · TAKIM DİZİLİŞİ",(0,1),None,(0.45,0.5,0.55,0.5)),
 ('5720d8dc',"45'","TOP TAŞIMA · CEZA SAHASINA DOĞRU",(0,1),(0.38,0.47,0.05,0.10),(0.4,0.5,0.55,0.6)),
 ('5213e1f6',"45'","CEZA SAHASINA GİRİŞ",(0,1),(0.56,0.76,0.07,0.12),(0.5,0.5,0.58,0.62)),
 ('42d39f99',"45'","CEZA SAHASI İÇİ · KRİTİK ANLAR",(0,1),(0.49,0.68,0.08,0.15),(0.5,0.5,0.52,0.62)),
 ('a3b94636',"49'","ORTA SAHA · GEÇİŞ OYUNU",(0,2),None,(0.35,0.55,0.5,0.55)),
 ('aa38ebcc',"57'","OFSAYT ÖNCESİ · SON SAVUNMA ARKASI",(0,2),None,(0.5,0.5,0.45,0.55)),
 ('df17417d',"","TOP HAKİMİYETİ · DİNAMO %33 – LEVERKUSEN %67",None,None,(0.0,0.0,0.0,0.0)),
]
import os
if os.environ.get('SEL'): SH=[SH[int(i)] for i in os.environ['SEL'].split(',')]
N=len(SH); T0=1.3
DURS=[float(x) for x in os.environ['DURS'].split(',')] if os.environ.get('DURS') else [10.0]*N
ST=[T0+sum(DURS[:i]) for i in range(N)]
T_END=T0+sum(DURS)+0.7
imgs=[]
for f,*_ in SH:
    im=Image.open(U+f+'-image.png').convert('RGB')
    r=max(CW_/im.width,CH_/im.height); im=im.resize((int(im.width*r)+2,int(im.height*r)+2),Image.LANCZOS); imgs.append(im)
cardmask=rr_mask(CW_,CH_,26)
def window(im,pan,p):
    z=1.0+0.13*eio(p)
    bw,bh=im.size; ww,wh=CW_/z,CH_/z
    fx=lerp(pan[0],pan[2],p); fy=lerp(pan[1],pan[3],p)
    cx=bw*fx; cy=bh*fy
    x0=min(max(cx-ww/2,0),bw-ww); y0=min(max(cy-wh/2,0),bh-wh)
    return x0,y0,ww,wh
def card_at(i,p):
    im=imgs[i]; x0,y0,ww,wh=window(im,SH[i][5],p)
    c=im.crop((int(x0),int(y0),int(x0+ww),int(y0+wh))).resize((CW_,CH_),Image.BILINEAR).convert('RGBA')
    return c,(x0,y0,ww,wh)
def title_img(t,sz=80):
    im=Image.new('RGBA',(1100,sz+30),(0,0,0,0)); d=ImageDraw.Draw(im)
    d.text((6,sz//2+8),t,font=A(sz),fill=(0,0,0,150),anchor='lm'); d.text((0,sz//2+2),t,font=A(sz),fill=WHITE,anchor='lm'); return im
TITLE=title_img('MAÇTAN KESİTLER',84)
def tag(text,col=YEL,fg=(10,10,10),sz=34):
    f=A(sz); bb=f.getbbox(text); tw=bb[2]-bb[0]
    im=Image.new('RGBA',(tw+44,sz+26),(0,0,0,0)); d=ImageDraw.Draw(im)
    d.rounded_rectangle((0,0,im.width-1,im.height-1),10,fill=col+(255,)); d.text((im.width//2,im.height//2+1),text,font=f,fill=fg,anchor='mm'); return im
TAG=pair(crest('dinamo'),crest('lev'))
def brackets(layer,x,y,w,h,L,col=YEL,th=6):
    d=ImageDraw.Draw(layer); m=14
    for (px,py,sx,sy) in [(x+m,y+m,1,1),(x+w-m,y+m,-1,1),(x+m,y+h-m,1,-1),(x+w-m,y+h-m,-1,-1)]:
        d.line([(px,py),(px+sx*L,py)],fill=col+(255,),width=th); d.line([(px,py),(px,py+sy*L)],fill=col+(255,),width=th)
def render(t,f):
    fr=bg.frame(f)
    pt=eo3(prog(t,0,0.7)); paste_a(fr,TITLE,(150,26-int((1-pt)*40)),pt)
    pt2=eo3(prog(t,0.25,0.9)); paste_a(fr,TAG,(1770-TAG.width,34+int((1-pt2)*20)),pt2)
    # which shot
    k=0
    for ii in range(N):
        if t>=ST[ii]: k=ii
    SD=DURS[k]
    lt=t-ST[k]   # local time
    p=clamp(lt/SD)
    # card appear
    ci=eo3(prog(t,0.4,1.2))
    c,(wx0,wy0,ww,wh)=card_at(k,p)
    cd=c.copy()
    # overlays inside card
    ov=Image.new('RGBA',(CW_,CH_),(0,0,0,0)); od=ImageDraw.Draw(ov)
    # bottom gradient
    g=np.zeros((230,CW_,4),np.uint8); g[...,3]=(np.linspace(0,215,230)[:,None]*np.ones((1,CW_))).astype(np.uint8); ov.alpha_composite(Image.fromarray(g),(0,CH_-230))
    sh=SH[k]
    cap_in=eo3(prog(lt,0.25,0.8)); cap_out=1-eio(prog(lt,SD-0.3,SD-0.05))
    ca=cap_in*cap_out
    # caption bar
    if ca>0.01:
        lay=Image.new('RGBA',(CW_,140),(0,0,0,0)); ld=ImageDraw.Draw(lay)
        x=50
        if sh[1]:
            tg=tag(sh[1],YEL,(10,10,10),44); lay.alpha_composite(tg,(x,32)); x+=tg.width+22
        else:
            tg=tag('İSTATİSTİK',RED,(255,255,255),44); lay.alpha_composite(tg,(x,32)); x+=tg.width+22
        ld.text((x,70),sh[2],font=A(50 if len(sh[2])>34 else 54),fill=WHITE,anchor='lm')
        if sh[3] is not None:
            ld.text((CW_-50,74),f'DİNAMO  {sh[3][0]} – {sh[3][1]}  LEVERKUSEN',font=M(24,'ExtraBold'),fill=(210,210,214),anchor='rm')
        a=lay.split()[3].point(lambda v:int(v*ca)); lay.putalpha(a)
        ov.alpha_composite(lay,(0,CH_-150+int((1-ca)*30)))
    # ring
    if sh[4] is not None:
        rp=eo3(prog(lt,0.9,1.5))*cap_out
        if rp>0.01:
            fx,fy,rx,ry=sh[4]; im=imgs[k]
            sx=(fx*im.width-wx0)/ww*CW_; sy=(fy*im.height-wy0)/wh*CH_
            rxp=rx*im.width/ww*CW_*rp; ryp=ry*im.height/wh*CH_*rp
            pulse=0.5+0.5*math.sin(lt*7)
            for j,(grow,al,wd) in enumerate([(1.0,255,6),(1.0+0.12*pulse,int(120*(1-pulse*0.5)),3)]):
                od.ellipse((sx-rxp*grow,sy-ryp*grow,sx+rxp*grow,sy+ryp*grow),outline=YEL+(int(al*rp),),width=wd)
            # label
            lb=tag('DİKKAT',RED,(255,255,255),30)
            ov.alpha_composite(lb,(int(max(10,min(CW_-lb.width-10,sx-lb.width/2))),int(max(10,sy-ryp-lb.height-14))))
    # counter chip top-left
    ch=tag(f'POZİSYON {k+1:02d} / {N}',(14,14,16),(235,235,238),26)
    chl=ch.copy(); ov.alpha_composite(chl,((CW_-chl.width)//2+120,24))
    # brackets
    bl=int(70*eo3(prog(lt,0.05,0.5)))
    brackets(ov,0,0,CW_,CH_,bl)
    cd.alpha_composite(ov)
    cd.putalpha(cardmask)
    # card frame
    frame=Image.new('RGBA',(CW_+8,CH_+8),(0,0,0,0)); ImageDraw.Draw(frame).rounded_rectangle((0,0,CW_+7,CH_+7),30,outline=(70,70,78,255),width=3)
    paste_a(fr,frame,(CX-4,CY-4+int((1-ci)*50)),ci)
    paste_a(fr,cd,(CX,CY+int((1-ci)*50)),ci)
    # slash transition at shot starts (k>0) and first
    for kk in range(1,N):
        ts=ST[kk]
        sp=prog(t,ts-0.12,ts+0.38)
        if 0<sp<1:
            xx=lerp(-500,W+500,eio(sp))
            lay=Image.new('RGBA',(W,H),(0,0,0,0)); ld=ImageDraw.Draw(lay)
            ld.polygon([(xx-260,H),(xx,0),(xx+230,0),(xx-30,H)],fill=RED+(255,))
            ld.polygon([(xx-300,H),(xx-40,0),(xx-10,0),(xx-270,H)],fill=(255,255,255,255))
            fr.alpha_composite(lay)
    # progress ticks
    d=ImageDraw.Draw(fr); tw=118; gap=10; x0=(W-(N*tw+(N-1)*gap))//2
    for i in range(N):
        x=x0+i*(tw+gap)
        d.rounded_rectangle((x,1032,x+tw,1038),3,fill=(60,60,66))
        if i<k or t>=T0+sum(DURS): d.rounded_rectangle((x,1032,x+tw,1038),3,fill=(245,245,245))
        elif i==k: d.rounded_rectangle((x,1032,x+max(6,int(tw*p)),1038),3,fill=YEL)
    d.text((W-60,60),'SEFER İPÇİ',font=A(26),fill=(255,255,255,90),anchor='rm') if False else None
    fo=prog(t,T_END-0.7,T_END)
    if fo>0: fr.alpha_composite(Image.new('RGBA',(W,H),(0,0,0,int(255*fo))))
    return fr
if __name__=='__main__':
    if len(sys.argv)>1:
        for tt in [2.0,5.0,20.5,31.5]:
            render(tt,int(tt*30)).convert('RGB').save(f'{TMP}d_{tt}.jpg',quality=88)
    else:
        encode(CIKTI+'Dinamo_Leverkusen_Kesitler_Kisa.mp4',int(T_END*FPS),render)
