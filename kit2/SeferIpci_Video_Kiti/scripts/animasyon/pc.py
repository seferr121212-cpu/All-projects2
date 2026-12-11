import sys as _s, os as _o; _s.path.insert(0,_o.path.join(_o.path.dirname(_o.path.abspath(__file__)),'..','..')); from config import *
import sys
from common import *
bjk_l,lev_l=load_logos(); bg=BG()
U=GIRDILER; O=CIKTI
RED=(227,34,33); WHITE=(245,245,245); YEL=(255,214,0); GREY=(170,170,176)
def black_to_alpha(img):
    a=np.array(img.convert('RGB')).astype(np.float32); al=np.clip(a.max(axis=2)*3.2,0,255)
    return Image.fromarray(np.dstack([a.astype(np.uint8),al.astype(np.uint8)]))
ELF=fit(black_to_alpha(Image.open(U+'7c8e5be1-image.png')),84)
def txt(t,font,fill=WHITE,anchor='lm'):
    w=int(ImageDraw.Draw(Image.new('RGBA',(1,1))).textlength(t,font=font))+24; h=int(font.size*1.5)
    im=Image.new('RGBA',(w,h),(0,0,0,0)); ImageDraw.Draw(im).text((12 if anchor[0]=='l' else w//2,h//2),t,font=font,fill=fill,anchor=anchor); return im
def alpha(im,a):
    im=im.copy(); im.putalpha(im.split()[3].point(lambda v:int(v*a))); return im
def underline(layer,x0,x1,y,col=RED,a=255,th=5): ImageDraw.Draw(layer).rounded_rectangle((x0,y,max(x1,x0+1),y+th),2,fill=col+(a,))
def stat(fr,t,t0,cx,cy,val,label,big=140,col=WHITE,suf=''):
    p=eo3(prog(t,t0,t0+0.55))
    if p<=0: return
    c=eo3(prog(t,t0+0.1,t0+1.0)); v=round(val*c)
    n=txt(str(v)+suf,A(big),col,'mm'); l=txt(label,M(32,'ExtraBold'),WHITE,'mm')
    paste_a(fr,n,(cx-n.width//2,cy-n.height//2+int((1-p)*40)),p)
    lay=Image.new('RGBA',(l.width+20,l.height+20),(0,0,0,0)); lay.alpha_composite(l,(10,0)); underline(lay,10,10+int(l.width*p),l.height+2)
    paste_a(fr,lay,(cx-lay.width//2,cy+big//2+2+int((1-p)*30)),p)

def make_card(photo,name,tag,logo=None,badge=None):
    CW,CH=520,630
    ph=photo.convert('RGBA').resize((CW,CH),Image.LANCZOS)
    card=Image.new('RGBA',(CW,CH+110),(0,0,0,0)); cm=rr_mask(CW,CH+110,28)
    base=Image.new('RGBA',(CW,CH+110),(14,14,16,255)); base.paste(ph,(0,0)); base.putalpha(cm)
    d=ImageDraw.Draw(base); d.rounded_rectangle((0,0,CW-1,CH+109),28,outline=RED+(255,),width=5)
    d.text((34,CH+52),name,font=A(80),fill=WHITE,anchor='lm'); d.rounded_rectangle((34,CH+94,34+200,CH+99),3,fill=RED+(255,))
    lg=fit(logo or bjk_l,92); base.alpha_composite(lg,(CW-lg.width-24,CH+9))
    if badge:
        d.rounded_rectangle((352,12,CW-14,126),18,fill=RED+(255,)); d.text((435,60),badge[0],font=A(76),fill=WHITE,anchor='mm'); d.text((435,104),badge[1],font=M(15,'ExtraBold'),fill=(255,255,255),anchor='mm')
    return base

class Foot:
    def __init__(s,clips): s.clips=clips; s.i=0; s.cap=None; s.n=0; s.last=None
    def get(s):
        while True:
            if s.cap is None:
                if s.i>=len(s.clips): return s.last
                s.cap=cv2.VideoCapture(s.clips[s.i])
            ok,fr=s.cap.read()
            if ok:
                s.last=fr; return fr
            s.cap.release(); s.cap=None; s.i+=1
def footframe(fr,crop=True):
    if fr is None: return Image.new('RGBA',(W,H),(0,0,0,255))
    c=fr[0:820,230:1690] if crop else fr; c=cv2.resize(c,(W,H),interpolation=cv2.INTER_LINEAR)
    c=(c.astype(np.float32)*0.46).clip(0,255).astype(np.uint8)
    # left-to-right shade
    g=np.linspace(0.55,1.0,W,dtype=np.float32)[None,:,None]; c=(c*g).astype(np.uint8)
    return Image.fromarray(cv2.cvtColor(c,cv2.COLOR_BGR2RGB)).convert('RGBA')

def build(out,name,tag,photo,rows,hl,hlrow,clips,D,test=None,logo=None,badge=None,crop=True,src='Beşiktaş JK',head='SEZON İSTATİSTİKLERİ'):
    card=make_card(photo,name,tag,logo,badge); foot=Foot(clips)
    X=790
    def render(t,f):
        fr=footframe(foot.get(),crop)
        cp=back(prog(t,0.1,0.8)); cy0=130+int((1-eo3(prog(t,0.1,0.8)))*60); fl=int(6*math.sin(t*1.6))
        paste_a(fr,card,(110,cy0+fl-30),clamp(cp))
        lay=Image.new('RGBA',(W,H),(0,0,0,0))
        hd=txt(head,A(78),WHITE,'lm'); lay.alpha_composite(hd,(X,120)); underline(lay,X+10,X+10+int(hd.width*eo3(prog(t,0.5,1.1)))-20,212)
        tg=Image.new('RGBA',(430,56),(0,0,0,0)); ImageDraw.Draw(tg).rounded_rectangle((0,0,429,55),10,fill=YEL+(255,)); ImageDraw.Draw(tg).text((215,29),tag,font=A(34),fill=(10,10,10),anchor='mm'); lay.alpha_composite(tg,(X+10,244))
        for k,(lab,vals,logo) in enumerate(rows):
            y0=350+k*300; t0=0.9+0.9*k
            p=eo3(prog(t,t0-0.2,t0+0.4))
            if p>0:
                box=Image.new('RGBA',(1060,270),(0,0,0,0)); bd=ImageDraw.Draw(box)
                on=(hlrow==k)
                bd.rounded_rectangle((0,0,1059,269),22,fill=(255,255,255,18),outline=(YEL if on else (255,255,255))+((255 if on else 40),),width=(4 if on else 2))
                if on:
                    q=eo3(prog(t,3.0,3.6)); 
                    if q<1: bd.rounded_rectangle((0,0,1059,269),22,outline=(255,255,255,int(40*(1-q))),width=2)
                lt=txt(lab,A(48),YEL if on else WHITE,'lm'); box.alpha_composite(lt,(24,8))
                if logo is not None: box.alpha_composite(logo,(24+lt.width-8,18+ (0)))
                paste_a(lay,box,(X-10,y0-40+int((1-p)*30)),p)
            for j,vv in enumerate(vals):
                v,l=vv[0],vv[1]; sf=vv[2] if len(vv)>2 else ''
                stat(lay,t,t0+0.15*j,X+170+j*340,y0+100,v,l,col=(YEL if (hlrow==k and l!='MAÇ') else WHITE),suf=sf)
        q=eo3(prog(t,3.4,4.1))
        if q>0:
            pill=Image.new('RGBA',(1060,86),(0,0,0,0)); ImageDraw.Draw(pill).rounded_rectangle((0,0,1059,85),16,fill=YEL+(255,)); ImageDraw.Draw(pill).text((530,44),hl,font=A(50),fill=(10,10,10),anchor='mm')
            paste_a(lay,pill,(X-10,945+int((1-q)*24)),q)
        fr.alpha_composite(lay)
        d=ImageDraw.Draw(fr); d.text((W-60,H-40),'SEFER İPÇİ',font=A(26),fill=(255,255,255,70),anchor='rm'); d.text((60,H-40),'Görüntü kaynağı: '+src,font=M(20,'Bold'),fill=(255,255,255,110),anchor='lm')
        k=min(prog(t,0,0.35),1-prog(t,D-0.4,D))
        return Image.blend(Image.new('RGBA',(W,H),(0,0,0,255)),fr,k)
    if test:
        for tt in test:
            foot.__init__(clips)
            for _ in range(int(tt*FPS)): foot.get()
            render(tt,int(tt*FPS)).convert('RGB').save(f'{TMP}pc_{name}_{tt}.jpg',quality=88)
    else: encode(out,int(D*FPS),render)

OL=Image.open(U+'6875661c-image.webp').convert('RGB').crop((390,160,1740,1796))
TR=Image.open(U+'73b3c92c-image.jpg').convert('RGB')
TR=TR.resize((int(TR.width*2.4),int(TR.height*2.4)),Image.LANCZOS).filter(ImageFilter.UnsharpMask(2,90,2))
TRc=TR.crop(((TR.width-int(TR.height*520/630))//2,0,(TR.width+int(TR.height*520/630))//2,TR.height))
CL=lambda n:O+n
JOBS={
 'T':dict(out=O+'Oyuncu_Karti_Trossard.mp4',name='TROSSARD',tag='BEŞİKTAŞ · 2026-27 SEZONU',photo=TRc,
   rows=[('SÜPER LİG',[(12,'MAÇ'),(3,'GOL'),(4,'ASİST')],None),('AVRUPA LİGİ',[(4,'MAÇ'),(0,'GOL'),(0,'ASİST')],ELF)],
   hl='SÜPER LİG: 3 GOL + 4 ASİST = 7 GOL KATKISI',hlrow=0,clips=[CL('Antreman_4_Top_Calismasi.mp4'),CL('Antreman_2_Isinma.mp4')],D=15.0),
 'O':dict(out=O+'Oyuncu_Karti_Olaitan.mp4',name='OLAITAN',tag='BEŞİKTAŞ · 2026-27 SEZONU',photo=OL,
   rows=[('SÜPER LİG',[(12,'MAÇ'),(1,'GOL'),(3,'ASİST')],None),('AVRUPA LİGİ',[(5,'MAÇ'),(3,'GOL'),(3,'ASİST')],ELF)],
   hl='AVRUPA LİGİ: 3 GOL + 3 ASİST = 6 GOL KATKISI',hlrow=1,clips=[CL('Antreman_5_Kaleci_Calismasi.mp4'),CL('Antreman_3_Engel_Calismasi.mp4')],D=17.5),
}
import maza
SCH=Image.open(U+'b45cc4f1-image.jpg').convert('RGB').crop((770,40,1570,1010))
LV=lambda n:O+n
BLF=None
JOBS['S']=dict(out=O+'Oyuncu_Karti_Schick.mp4',name='SCHICK',tag='LEVERKUSEN · 2026-27 SEZONU',photo=SCH,logo=lev_l,crop=False,src='Bayer 04 Leverkusen',
   rows=[('BUNDESLİGA',[(12,'MAÇ'),(13,'GOL'),(2,'ASİST')],None),('AVRUPA LİGİ',[(5,'MAÇ'),(2,'GOL'),(0,'ASİST')],ELF)],
   hl='BUNDESLİGA: 13 GOL + 2 ASİST = 15 GOL KATKISI',hlrow=0,clips=[LV('Leverkusen_2_Pas_Top_Calismasi.mp4'),LV('Leverkusen_3_Yakin_Plan.mp4')],D=15.0)
JOBS['M']=dict(out=O+'Oyuncu_Karti_Maza.mp4',name='MAZA',tag='LEVERKUSEN · 2026-27 SEZONU',photo=maza.ph.convert('RGB'),logo=lev_l,crop=False,src='Bayer 04 Leverkusen',badge=('30','FORMA NO'),head='PAS İSTATİSTİKLERİ',
   rows=[('BUNDESLİGA',[(11,'MAÇ'),(80,'PAS İSABETİ','%'),(311,'İSABETLİ PAS')],None),('AVRUPA LİGİ',[(4,'MAÇ'),(89,'PAS İSABETİ','%'),(94,'İSABETLİ PAS')],ELF)],
   hl='TOPLAM: 4 GOL + 4 ASİST = 8 GOL KATKISI',hlrow=-1,clips=[LV('Leverkusen_5_Dar_Alan_Oyunu.mp4'),LV('Leverkusen_1_Toplanti_Isinma.mp4'),LV('Leverkusen_4_Teknik_Ekip.mp4')],D=14.0)
if __name__=='__main__':
    mode=sys.argv[1]; keys=sys.argv[2:] or ['T','O']
    for k in keys:
        j=dict(JOBS[k]); 
        if mode=='test': build(test=(1.5,4.5,10.0),**j)
        else: build(**j)
