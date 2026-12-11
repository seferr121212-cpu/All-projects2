import sys as _s, os as _o; _s.path.insert(0,_o.path.join(_o.path.dirname(_o.path.abspath(__file__)),'..','..')); from config import *
import sys
sys.argv=['x']
import numpy as np
from gh import *
from PIL import ImageFilter, ImageFont
TW,TH=1280,720
# --- arka plan: bulanık stadyum + yumuşak geçişler ---
base=cover(F3.convert('RGB'),TW,TH,.5,.3).filter(ImageFilter.GaussianBlur(22))
arr=np.asarray(base).astype(np.float32)*0.38
yy,xx=np.mgrid[0:TH,0:TW].astype(np.float32)
# sağda kişinin arkasında yumuşak kırmızı ışık
r=np.exp(-(((xx-1040)/430)**2+((yy-430)/420)**2))
arr=arr*(1-0.85*r[...,None])+np.array([200,20,28],np.float32)*0.85*r[...,None]
# kenarlarda karartma
v=np.clip(((xx-TW/2)/(TW*0.62))**2+((yy-TH/2)/(TH*0.75))**2,0,1)
arr*=(1-0.55*v)[...,None]
im=Image.fromarray(np.clip(arr,0,255).astype(np.uint8)).convert('RGBA')
d=ImageDraw.Draw(im)
# ince kırmızı çapraz çizgi (stadyumlu kapaktaki gibi)
d.line((760,TH,1020,0),fill=(214,18,26,255),width=6)
# --- solda oyuncu: sağa doğru eriyen ---
GW=600
ph=cover(F3.convert('RGB'),GW,TH,.5,.06).convert('RGBA')
m=np.ones((TH,GW),np.float32)
fx=np.clip((GW-np.arange(GW))/230,0,1)**1.3; m*=fx[None,:]
fy=np.clip((TH-np.arange(TH))/420,0,1)[:,None]*0.7+0.3; m*=fy
ph.putalpha(Image.fromarray((m*255).astype(np.uint8)))
im.alpha_composite(ph,(0,0))
# --- kişi (küçültülmüş), sağda ---
p=Image.open(GIRDILER+'person.png').convert('RGBA')
a=np.array(p); a[515:550,680:720,3]=0; p=Image.fromarray(a)
s=0.72; p=p.resize((int(p.width*s),int(p.height*s)),Image.LANCZOS)
x=TW-p.width+40; y=TH-p.height+6
sh=Image.new('RGBA',p.size,(0,0,0,255)); sh.putalpha(p.split()[3].filter(ImageFilter.GaussianBlur(16)).point(lambda v:int(v*.8)))
im.alpha_composite(sh,(x-12,y)); im.alpha_composite(p,(x,y))
d=ImageDraw.Draw(im)
import os
FONTS={'barlow':FONTS+'BarlowCondensed-BlackItalic.ttf','bebas':FONTS+'BebasNeue-Regular.ttf','oswald':FONTS+'Oswald.ttf','teko':FONTS+'Teko.ttf','anton':None}
FK=os.environ.get('TFONT','barlow'); SC={'barlow':1.12,'bebas':1.12,'oswald':0.92,'teko':1.25,'anton':1.0}[FK]
def TF(size):
    if FONTS[FK] is None: return A(size)
    f=ImageFont.truetype(FONTS[FK],int(size*SC))
    try: f.set_variation_by_name('Bold' if FK=='oswald' else 'SemiBold')
    except Exception: pass
    return f
def txt(t,xy,size,fill,anchor='la'):
    f=TF(size); d.text((xy[0]+5,xy[1]+6),t,font=f,fill=(0,0,0),anchor=anchor); d.text(xy,t,font=f,fill=fill,anchor=anchor,stroke_width=2,stroke_fill=(0,0,0))
# etiket
tg='GÜNDEMDEKİ OYUNCU'; tf=M(24,'ExtraBold'); sp=4
tw=sum(int(tf.getlength(ch))+sp for ch in tg)-sp; w=tw+64; hh=50
tl=Image.new('RGBA',(w,hh),(0,0,0,0)); td=ImageDraw.Draw(tl)
td.rounded_rectangle((0,0,w-1,hh-1),12,fill=(10,10,12,150),outline=(255,255,255,55),width=1)
td.rounded_rectangle((12,12,18,hh-13),3,fill=(214,20,28,255))
xx=34
for ch in tg: td.text((xx,hh//2+1),ch,font=tf,fill=(255,255,255,240),anchor='lm'); xx+=int(tf.getlength(ch))+sp
im.alpha_composite(tl,(48,24)); d=ImageDraw.Draw(im)
txt('GHEDJEMİS',(44,392),128,WHITE)
f=TF(76); q1='BEŞİKTAŞ’A '; txt(q1,(48,560),76,WHITE); txt('UYAR MI?',(48+int(d.textlength(q1,font=f)),560),76,YEL)
# Frosinone -> BJK (arka plansız, büyük)
def outline(img,px,col=(255,255,255)):
    al=np.array(img.split()[3]); k=np.ones((2*px+1,2*px+1),np.uint8)
    import cv2; dil=cv2.GaussianBlur(cv2.dilate(al,k),(3,3),0)
    o=Image.new('RGBA',img.size,col+(0,)); o.putalpha(Image.fromarray(dil)); o.alpha_composite(img); return o
def shadow(img,r=10):
    s_=Image.new('RGBA',img.size,(0,0,0,255)); s_.putalpha(img.split()[3].filter(ImageFilter.GaussianBlur(r)).point(lambda v:int(v*.7))); return s_
def padd(img,p):
    o=Image.new('RGBA',(img.width+2*p,img.height+2*p),(0,0,0,0)); o.alpha_composite(img,(p,p)); return o
fr=Image.open(PHD+'FRO_ARMA.png').convert('RGBA'); fr=fr.resize((int(fr.width*175/fr.height),175),Image.LANCZOS); fr=padd(fr,14)
bj=Image.open(PHD+'BJK_ARMA.png').convert('RGBA'); bj=bj.resize((int(bj.width*205/bj.height),205),Image.LANCZOS); bj=outline(padd(bj,14),3)
cy=230; x0=438
for img,xx in ((fr,x0),(bj,x0+fr.width+110)):
    yy=cy-img.height//2; im.alpha_composite(shadow(img),(xx+4,yy+8)); im.alpha_composite(img,(xx,yy))
d=ImageDraw.Draw(im); ax=x0+fr.width+12; ay=cy
d.polygon([(ax,ay-10),(ax+50,ay-10),(ax+50,ay-30),(ax+88,ay),(ax+50,ay+30),(ax+50,ay+10),(ax,ay+10)],fill=WHITE)
im.convert('RGB').save(f'{TMP}kapak_{FK}.jpg',quality=92)
if os.environ.get('FINAL'): im.convert('RGB').save(CIKTI+'GH_Kapak.png'); im.convert('RGB').save(CIKTI+'GH_Kapak.jpg',quality=92)
print('ok')
