import sys as _s, os as _o; _s.path.insert(0,_o.path.join(_o.path.dirname(_o.path.abspath(__file__)),'..','..')); from config import *
import sys, os
from common import *
YEL=(255,214,0); RED=(214,20,28); WHITE=(245,245,245); GREY=(175,175,182)
bg=BG(); bjk,lev=load_logos()
U=GIRDILER; O=CIKTI; PHD=PHOTOS

# ---------------- VERİLER (tek yerden değiştirilir) ----------------
FOOT_DATE='Veriler: 8 Aralık 2026'
BJK_WINGERS=[  # ad, foto, dk, gol, asist
 ('ČERNÝ','CER',710,3,1),
 ('RASHICA','RAS',257,1,0),
 ('POKU','POK',378,2,2)]
TABLO=[  # sıra, isim, kulüp, index, dk, gol, asist, şut, isabetli  (Ballet bilerek çıkarıldı)
 (1,'Greenwood','Fenerbahçe',211,940,8,4,46,20),
 (2,'Salah','Trabzonspor',205,1162,9,4,35,18),
 (3,'Akgün','Galatasaray',204,1052,3,1,21,7),
 (4,'Skov Olsen','Başakşehir',188,981,3,2,21,8),
 (5,'Türüç','Konyaspor',187,983,1,3,25,8),
 (6,'Sorescu','Gaziantep',185,1116,2,1,27,7),
 (7,'Černý','Beşiktaş',185,710,3,1,17,9),
 (8,'Ünder','Çorum',184,698,4,2,15,8),
 (9,'Sané','Galatasaray',184,538,None,None,12,5),
 (10,'Fakılı','Beşiktaş',184,419,2,1,14,9)]
SEZON=[  # etiket, 2025-26 Serie B, 2026-27 Serie A, ondalık
 ('MAÇ',37,12,0),('GOL',15,2,0),('ASİST',3,4,0),('ŞUT',106,41,0),
 ('İSABETLİ ŞUT',37,17,0),('MAÇ BAŞINA ŞUT',106/37,41/12,1)]
SERIE_NOTU='Serie A 2026-27: 14. hafta (Inter maçı) dahil · 953 dakika'
BENCH=[('KALECİ',['DOĞAN']),('BEK',['RIDVAN','TAYLAN']),('STOPER',['ÜMİT','YASİN']),('ORTA SAHA',['MİRETTİ','NDİDİ']),('SOL KANAT',['İLHAN']),('SAĞ KANAT',['ČERNÝ','RASHICA','POKU']),('FORVET',['OH','SEMİH'])]
YORUM=("Eğer gerçekten 15-20 milyon seviyelerinde ödeme yapılacaksa, bonservisi için bu gerçekten bu kalitede bir oyuncu için pahalı kalır "
 "ve beklentilerin altında kalabilme ihtimali var. Ancak benim görüşüm, pozisyonlarını daha iyi değerlendirebilen ve daha kaba tabirle "
 "akıllı top kullanabilen, pozisyonda maksimum seviyede gaddarlığını gösterebilmesi gerekiyor.")

# ---------------- FOTOĞRAFLAR ----------------
def op(f,rgb=False):
    im=Image.open(f); return im.convert('RGB').convert('RGBA') if rgb else im.convert('RGBA')
GRE=op(U+'cb04dbf1-image.webp'); SAL=op(U+'6bea7532-image.webp'); AKG=op(U+'2034ecfc-image.webp',True)
RAS=op(U+'278cbbfa-image.png'); _w=Image.new('RGBA',RAS.size,(255,255,255,255)); _w.alpha_composite(RAS); RAS=_w; POK=op(U+'1c39aec6-image.jpg',True); CER=op(PHD+'CERNY.png',True)
F1=op(U+'3ebc835f-image.jpg',True); F2=op(U+'72dccb11-image.jpg',True); F3=op(U+'240b288d-image.jpg',True)
PHO={'CER':CER,'RAS':RAS,'POK':POK}
FAK=op(U+'e74fca91-image.png'); SAN=op(U+'1cbf40ad-image.webp',True); CEN=op(U+'a93fbd81-image.webp',True); SOR=op(U+'d4750246-image.webp',True)
TUR=op(U+'9c94a7ab-image.webp',True); SKO=op(U+'0fb00cab-image.jpg',True); SEM=op(U+'4e735fa9-image.jpg',True); MIR=op(U+'4510e959-image.jpg',True)
NDI=op(U+'496ee6db-image.png'); RID=op(U+'1bf2aa40-image.jpg',True); DOG=op(U+'4d011531-image.jpg',True); YAS=op(U+'96a523da-image.jpg',True); UMI=op(U+'6210b527-image.jpg',True)
def tile(img,h,pad=14,bgc=(255,255,255),r=16):
    img=img.convert('RGBA'); w=int(img.width*(h-2*pad)/img.height); im=img.resize((w,h-2*pad),Image.LANCZOS)
    t=Image.new('RGBA',(w+2*pad,h),bgc+(255,)); t.alpha_composite(im,(pad,pad)); t.putalpha(rr_mask(t.width,h,r)); return t
SERA=Image.open(U+'3fb6e88c-image.webp').convert('RGBA'); SERB=Image.open(U+'2c6f8bb1-image.png').convert('RGBA')
FRO=Image.open(U+'ba006c4e-image.jpg').convert('RGBA').crop((262,118,428,318))
def pst(im,img,pos,alpha=1.0):
    if alpha<=0.003: return
    m=img.split()[3]
    if alpha<0.999: m=m.point(lambda v:int(v*alpha))
    im.paste(img.convert('RGB'),(int(pos[0]),int(pos[1])),m)
def sqc(img,cx,cy,s):
    x0=int(cx-s/2); y0=int(cy-s/2); return img.crop((x0,y0,x0+s,y0+s))
def avatar(img,d=120,ring=(255,255,255),bgc=(238,238,240)):
    img=img.convert('RGBA').resize((d,d),Image.LANCZOS)
    base=Image.new('RGBA',(d,d),bgc+(255,)); base.alpha_composite(img)
    m=Image.new('L',(d*4,d*4),0); ImageDraw.Draw(m).ellipse((0,0,d*4-1,d*4-1),fill=255); m=m.resize((d,d),Image.LANCZOS)
    base.putalpha(m); out=Image.new('RGBA',(d+8,d+8),(0,0,0,0)); ImageDraw.Draw(out).ellipse((0,0,d+7,d+7),fill=ring+(255,))
    out.alpha_composite(base,(4,4)); return out
def initial_av(txt,d=120,col=(60,60,68)):
    out=Image.new('RGBA',(d+8,d+8),(0,0,0,0)); dd=ImageDraw.Draw(out)
    dd.ellipse((0,0,d+7,d+7),fill=(255,255,255,255)); dd.ellipse((4,4,d+3,d+3),fill=col+(255,))
    dd.text(((d+8)//2,(d+8)//2+2),txt[0],font=A(int(d*0.5)),fill=(255,255,255),anchor='mm'); return out
AV={'Greenwood':sqc(GRE,540,270,560),'Salah':sqc(SAL,615,175,340),'Akgün':sqc(AKG,380,135,270),
    'Černý':sqc(CER,240,200,420),'GHE':sqc(F3,215,140,270),'GHE1':sqc(F1,250,170,300),'GHE2':sqc(F2,250,170,300),
    'RAS':sqc(RAS,115,95,190),'POK':sqc(POK,115,95,190),'CER':sqc(CER,240,200,420),
    'Fakılı':sqc(FAK,115,82,150),'Sané':sqc(SAN,378,100,200),'Ünder':sqc(CEN,150,185,300),'Sorescu':sqc(SOR,150,180,300),
    'Türüç':sqc(TUR,660,250,380),'Skov Olsen':sqc(SKO,200,120,230),'SEMİH':sqc(SEM,385,75,170),'MİRETTİ':sqc(MIR,335,90,170),
    'NDİDİ':sqc(NDI,115,85,150),'YASİN':sqc(YAS,115,80,150),'ÜMİT':sqc(UMI,118,85,150),'RIDVAN':sqc(RID,115,80,150),'DOĞAN':sqc(DOG,205,178,120)}
def cover(img,w,h,cx=.5,cy=.25):
    r=max(w/img.width,h/img.height); im=img.resize((int(img.width*r)+1,int(img.height*r)+1),Image.LANCZOS)
    x=int((im.width-w)*cx); y=int((im.height-h)*cy); return im.crop((x,y,x+w,y+h))
def rcard(img,w,h,r=26,border=RED,bw=5,cy=.25):
    c=cover(img,w,h,.5,cy).convert('RGBA'); c.putalpha(rr_mask(w,h,r))
    ImageDraw.Draw(c).rounded_rectangle((0,0,w-1,h-1),r,outline=border+(255,),width=bw); return c
def wrap(text,font,maxw):
    out=[];cur=''
    for w in text.split(' '):
        t=(cur+' '+w).strip()
        if font.getlength(t)<=maxw: cur=t
        else: out.append(cur); cur=w
    out.append(cur); return out
def fmt(v,dec=0): return f'{v:.{dec}f}'.replace('.',',') if dec else str(int(round(v)))
def header(im,t,tag,title,tsize=90):
    d=ImageDraw.Draw(im,'RGBA')
    pa=eo3(prog(t,0.1,0.6)); tf=M(30,'ExtraBold'); w=int(d.textlength(tag,font=tf))+50
    d.rectangle((90,36,90+int(w*pa),88),fill=YEL)
    if pa>.95: d.text((115,45),tag,font=tf,fill=(10,10,10))
    pt=eo3(prog(t,0.3,0.9)); d.text((90,98+int(20*(1-pt))),title,font=A(tsize),fill=(255,255,255,int(255*pt)))
def footer(im,txt):
    ImageDraw.Draw(im,'RGBA').text((W-90,H-36),txt,font=M(20,'Bold'),fill=(255,255,255,170),anchor='rm')
_nx=Image.open(LOGO).convert('RGBA'); _nx=_nx.crop(_nx.getbbox())
_nx=_nx.resize((int(_nx.width*40/_nx.height),40),Image.LANCZOS)
NEX=Image.new('RGBA',_nx.size,(255,255,255,0)); NEX.putalpha(_nx.split()[3].point(lambda v:int(min(255,v*1.15)*0.85)))
def finish(im,t,D):
    im.paste(NEX.convert('RGB'),(90,H-50),NEX.split()[3])
    k=min(prog(t,0,0.3),1-prog(t,D-0.4,D)); return Image.blend(Image.new('RGB',(W,H),(0,0,0)),im,k)
def pitchimg(PW,PH,stripes=8):
    im=Image.new('RGBA',(PW,PH),(0,0,0,0)); d=ImageDraw.Draw(im)
    d.rounded_rectangle((0,0,PW-1,PH-1),26,fill=(14,70,34,240))
    for s in range(stripes):
        if s%2==0: d.rectangle((s*PW//stripes,0,(s+1)*PW//stripes,PH),fill=(18,84,41,240))
    m=Image.new('L',(PW,PH),0); ImageDraw.Draw(m).rounded_rectangle((0,0,PW-1,PH-1),26,fill=255)
    im.putalpha(ImageChops.multiply(im.split()[3],m)); d=ImageDraw.Draw(im)
    L=(255,255,255,170); w=4; bx=int(PH*0.32); sx=int(PH*0.17)
    d.rounded_rectangle((8,8,PW-9,PH-9),20,outline=L,width=w); d.line((PW//2,8,PW//2,PH-9),fill=L,width=w)
    r=int(PH*0.12); d.ellipse((PW//2-r,PH//2-r,PW//2+r,PH//2+r),outline=L,width=w)
    for left in (True,False):
        x0=8 if left else PW-9; sg=1 if left else -1
        a=(x0,PH//2-int(PH*0.24),x0+sg*bx,PH//2+int(PH*0.24)); b=(x0,PH//2-int(PH*0.11),x0+sg*sx,PH//2+int(PH*0.11))
        for rc in (a,b): d.rectangle((min(rc[0],rc[2]),rc[1],max(rc[0],rc[2]),rc[3]),outline=L,width=w)
    return im
def bar(d,x,y,w,h,p,col,track=(255,255,255,28)):
    d.rounded_rectangle((x,y,x+w,y+h),h//2,fill=track)
    if p>0: d.rounded_rectangle((x,y,x+max(h,int(w*p)),y+h),h//2,fill=col)

# ---------------- 1) AÇILIŞ ----------------
def S1():
    D=7.5
    cards=[(F1,-9,(1170,560)),(F2,0,(1420,500)),(F3,8,(1670,580))]
    rc=[rcard(p,330,430,24,RED,5,.2) for p,_,_ in cards]; FC=tile(FRO,96,0,(20,40,80),16)
    def render(t,f):
        im=bg.frame(f).convert('RGB'); d=ImageDraw.Draw(im,'RGBA')
        pa=eo3(prog(t,0.1,0.6)); tf=A(46); tg='GÜNDEMDEKİ OYUNCU'; w=int(d.textlength(tg,font=tf))+60
        d.rectangle((90,170,90+int(w*pa),236),fill=YEL)
        if pa>.95: d.text((120,203),tg,font=tf,fill=(10,10,10),anchor='lm')
        for k,(txt,y) in enumerate((('FARÈS',270),('GHEDJEMİS',440))):
            p=eo3(prog(t,0.5+k*0.3,1.2+k*0.3)); lay=Image.new('RGBA',(1100,200),(0,0,0,0))
            ImageDraw.Draw(lay).text((0,0),txt,font=A(185),fill=WHITE+(int(255*p),)); pst(im,lay,(90+int(60*(1-p)),y))
        pl=eo3(prog(t,1.6,2.3)); d.rounded_rectangle((90,665,90+int(640*pl),673),4,fill=RED)
        for k,tx in enumerate(['FROSİNONE','24 YAŞ','SAĞ KANAT','SOL AYAKLI']):
            p=back(prog(t,2.2+k*0.2,2.8+k*0.2))
            if p<=0.01: continue
            wch=int(d.textlength(tx,font=M(30,'ExtraBold')))+44; x=90+sum(int(d.textlength(a,font=M(30,'ExtraBold')))+44+16 for a in ['FROSİNONE','24 YAŞ','SAĞ KANAT','SOL AYAKLI'][:k])
            sc=clamp(p); d.rounded_rectangle((x,710,x+int(wch*sc),766),28,fill=(255,255,255,30),outline=(255,255,255,120),width=2)
            if sc>.9: d.text((x+wch//2,738),tx,font=M(30,'ExtraBold'),fill=WHITE,anchor='mm')
        for k,((p_,rot,(cx,cy)),c) in enumerate(zip(cards,rc)):
            p=eo3(prog(t,1.0+k*0.35,1.8+k*0.35))
            if p<=0: continue
            r=c.rotate(rot+(1-p)*14,expand=True,resample=Image.BICUBIC)
            fl=int(7*math.sin(t*1.5+k)); pst(im,r,(cx-r.width//2,cy-r.height//2+int((1-p)*90)+fl),p)
        qf=back(prog(t,2.0,2.6))
        if qf>0.02: pst(im,FC,(560,156),clamp(qf))
        footer(im,'Analiz ve yorum videosu')
        return finish(im,t,D)
    return D,render

# ---------------- 2) BEŞİKTAŞ SAĞ KANATLARI ----------------
def S2():
    D=12.0
    CW_,CH_=520,700; PHH=360
    def mk(key):
        c=Image.new('RGBA',(CW_,CH_),(18,18,22,255)); ph=cover(PHO[key].convert('RGB'),CW_,PHH,.5,.12).convert('RGBA'); c.alpha_composite(ph,(0,0))
        lg=fit(bjk,70); c.alpha_composite(lg,(CW_-lg.width-18,18))
        m=rr_mask(CW_,CH_,28); c.putalpha(m); ImageDraw.Draw(c).rounded_rectangle((0,0,CW_-1,CH_-1),28,outline=RED+(255,),width=5); return c
    base=[mk(k) for _,k,*_ in BJK_WINGERS]
    X0=[120,700,1280]
    def render(t,f):
        im=bg.frame(f).convert('RGB'); header(im,t,'BEŞİKTAŞ','BEŞİKTAŞ\'IN SAĞ KANATLARI NE YAPTI?',84)
        for i,(nm,key,dk,g,a) in enumerate(BJK_WINGERS):
            t0=0.9+i*0.6; p=eo3(prog(t,t0,t0+0.7))
            if p<=0: continue
            c=base[i].copy(); d=ImageDraw.Draw(c,'RGBA')
            d.text((26,PHH+58),nm,font=A(70),fill=WHITE,anchor='lm'); d.rounded_rectangle((26,PHH+104,226,PHH+109),3,fill=RED)
            for j,(val,lab) in enumerate(((dk,'DAKİKA'),(g,'GOL'),(a,'ASİST'))):
                cx=26+86+j*170; q=eo3(prog(t,t0+0.5+j*0.2,t0+1.6+j*0.2))
                d.text((cx,PHH+190),str(round(val*q)),font=A(88),fill=YEL if j==1 else WHITE,anchor='mm'); d.text((cx,PHH+260),lab,font=M(22,'ExtraBold'),fill=GREY,anchor='mm')
            pst(im,c,(X0[i],250+int((1-p)*70)),p)
        footer(im,FOOT_DATE)
        return finish(im,t,D)
    return D,render

# ---------------- 3) SÜPER LİG SIRALAMASI ----------------
def S3():
    D=30.0
    AVS={}
    for r in TABLO:
        nm=r[1]; AVS[nm]=avatar(AV[nm],58,(255,214,0) if r[2]=='Beşiktaş' else (255,255,255)) if nm in AV else initial_av(nm,56)
    bl=fit(bjk,44)
    RY0=272; RH=73
    def render(t,f):
        im=bg.frame(f).convert('RGB'); header(im,t,'SÜPER LİG','PERFORMANS İNDEKSİ  ·  EN İYİ 10',84)
        d=ImageDraw.Draw(im,'RGBA')
        ph=eo3(prog(t,0.8,1.4))
        for x,tx,al in ((100,'#','l'),(215,'OYUNCU','l'),(670,'İNDEKS','l'),(945,'DAKİKA','m'),(1060,'GOL / ASİST','m'),(1220,'ŞUT / İSABETLİ','m')):
            d.text((x,238),tx,font=M(20,'ExtraBold'),fill=GREY+(int(255*ph),),anchor='lm' if al=='l' else 'mm')
        for k,(rk,nm,club,idx,dk,g,a,sh,so) in enumerate(TABLO):
            t0=1.2+k*0.33; p=eo3(prog(t,t0,t0+0.5))
            if p<=0: continue
            y=RY0+k*RH-int((1-p)*24); on=club=='Beşiktaş'; al=p
            d.rounded_rectangle((90,y,1290,y+RH-8),16,fill=(255,214,0,int(40*al)) if on else (255,255,255,int(16*al)),outline=(255,214,0,int(255*al)) if on else None,width=3 if on else 0)
            d.text((115,y+30),str(rk),font=A(34),fill=(255,255,255,int(255*al)),anchor='mm')
            pst(im,AVS[nm],(140,y-1),al)
            d.text((215,y+22),nm,font=M(28,'ExtraBold'),fill=(255,214,0,int(255*al)) if on else (255,255,255,int(255*al)),anchor='lm')
            d.text((215+int(M(28,'ExtraBold').getlength(nm))+14,y+24),club,font=M(20,'Bold'),fill=(190,190,196,int(255*al)),anchor='lm')
            q=eo3(prog(t,t0+0.2,t0+1.0)); bar(d,670,y+14,170,22,q*(idx-170)/(215-170),(255,214,0,255) if on else (214,20,28,255))
            d.text((850,y+25),str(round(idx*q)),font=A(34),fill=(255,255,255,int(255*al)),anchor='lm')
            d.text((945,y+30),str(dk),font=M(26,'Bold'),fill=(255,255,255,int(255*al)),anchor='mm')
            ga='—' if g is None else f'{g} / {a}'; d.text((1060,y+30),ga,font=M(26,'Bold'),fill=(255,255,255,int(255*al)),anchor='mm')
            d.text((1220,y+30),f'{sh} / {so}',font=M(26,'Bold'),fill=(255,255,255,int(255*al)),anchor='mm')
            if on: pst(im,bl,(596,y+7),al)
        qc=eo3(prog(t,0.5,1.1))
        if qc>0:
            cx0,cy0,cw,chh=1360,112,470,372
            d.rounded_rectangle((cx0,cy0,cx0+cw,cy0+chh),18,fill=(0,0,0,int(120*qc)),outline=(255,255,255,int(150*qc)),width=3)
            for (ax,ay,sx,sy) in ((cx0,cy0,1,1),(cx0+cw,cy0,-1,1),(cx0,cy0+chh,1,-1),(cx0+cw,cy0+chh,-1,-1)):
                d.line((ax+sx*6,ay+sy*6,ax+sx*46,ay+sy*6),fill=RED+(int(255*qc),),width=6); d.line((ax+sx*6,ay+sy*6,ax+sx*6,ay+sy*46),fill=RED+(int(255*qc),),width=6)
        pr=back(prog(t,5.6,6.4))
        if pr>0.02:
            w=470; PH=484
            panel=Image.new('RGBA',(w,PH),(0,0,0,0)); pd=ImageDraw.Draw(panel,'RGBA')
            pd.rounded_rectangle((0,0,w-1,PH-1),24,fill=(14,14,16,235),outline=YEL+(255,),width=4)
            pd.text((30,52),'BEŞİKTAŞ’TAN',font=M(26,'ExtraBold'),fill=GREY,anchor='lm'); pd.text((30,108),'2 İSİM İLK 10’DA',font=A(58),fill=WHITE,anchor='lm')
            pd.text((30,180),'7.  ČERNÝ',font=A(48),fill=YEL,anchor='lm'); pd.text((30,240),'10.  FAKILI',font=A(48),fill=YEL,anchor='lm')
            pd.rounded_rectangle((30,286,w-30,290),2,fill=(255,255,255,60))
            pd.text((30,340),'Rashica ve Poku',font=M(32,'ExtraBold'),fill=WHITE,anchor='lm'); pd.text((30,388),'bu listede yok.',font=M(32,'ExtraBold'),fill=WHITE,anchor='lm')
            pd.text((30,444),'Liste: performans indeksi sıralaması',font=M(20,'Bold'),fill=GREY,anchor='lm')
            pst(im,panel,(1360,510),clamp(pr))
        footer(im,FOOT_DATE)
        return finish(im,t,D)
    return D,render

# ---------------- 4) SEZON KARŞILAŞTIRMA ----------------
def S4():
    D=13.0
    av=avatar(AV['GHE2'],150,(255,255,255)); LB=tile(SERB,120,10); LA=tile(SERA,120,10); FB=tile(FRO,64,0,(20,40,80),12)
    def render(t,f):
        im=bg.frame(f).convert('RGB'); header(im,t,'FARÈS GHEDJEMİS','İKİ SEZON, İKİ LİG',90)
        d=ImageDraw.Draw(im,'RGBA')
        ph=eo3(prog(t,0.7,1.3)); pst(im,av,(960-av.width//2,235),ph)
        pst(im,LB,(110,240),ph); pst(im,LA,(W-110-LA.width,240),ph); pst(im,FB,(1010,338),ph)
        d.text((770,300),'2025-26 · SERIE B',font=A(48),fill=RED+(int(255*ph),),anchor='rm'); d.text((1150,300),'2026-27 · SERIE A',font=A(48),fill=YEL+(int(255*ph),),anchor='lm')
        for k,(lab,a,b,dec) in enumerate(SEZON):
            y=440+k*95; t0=1.2+k*0.7; p=eo3(prog(t,t0,t0+0.5))
            if p<=0: continue
            d.text((960,y+25),lab,font=M(26,'ExtraBold'),fill=WHITE+(int(255*p),),anchor='mm')
            mx=max(a,b); q=eo3(prog(t,t0+0.2,t0+1.2)); MW=560
            la=int(MW*a/mx*q); lb=int(MW*b/mx*q)
            d.rounded_rectangle((780-max(la,4),y+2,780,y+48),23,fill=(214,20,28,255)); d.rounded_rectangle((1140,y+2,1140+max(lb,4),y+48),23,fill=(255,214,0,255))
            d.text((780-max(la,4)-18,y+26),fmt(a*q,dec),font=A(46),fill=WHITE+(int(255*p),),anchor='rm'); d.text((1140+max(lb,4)+18,y+26),fmt(b*q,dec),font=A(46),fill=WHITE+(int(255*p),),anchor='lm')
        pn=eo3(prog(t,6.2,6.9))
        if pn>0: d.text((960,1020),SERIE_NOTU,font=M(22,'Bold'),fill=GREY+(int(255*pn),),anchor='mm')
        return finish(im,t,D)
    return D,render

# ---------------- 5) NOT KARTLARI ----------------
def icon(kind,S=64):
    K=4; Z=S*K; im=Image.new('RGBA',(Z,Z),(0,0,0,0)); d=ImageDraw.Draw(im); Wc=(255,255,255,255); u=Z/100
    P=lambda pts:[(x*u,y*u) for x,y in pts]
    if kind=='boot':
        d.polygon(P([(12,38),(40,38),(46,48),(72,56),(88,60),(90,70),(86,74),(12,74)]),fill=Wc)
        for x in (20,36,62,80): d.rectangle((x*u,74*u,(x+6)*u,82*u),fill=Wc)
        d.line(P([(44,50),(52,45)]),fill=(214,20,28,255),width=int(3*u)); d.line(P([(52,53),(60,48)]),fill=(214,20,28,255),width=int(3*u))
    elif kind=='dribble':
        d.line(P([(14,78),(34,46),(52,70),(74,32)]),fill=Wc,width=int(8*u),joint='curve')
        d.polygon(P([(64,26),(88,18),(82,42)]),fill=Wc); d.ellipse((8*u,70*u,26*u,88*u),fill=Wc)
    elif kind=='bolt':
        d.polygon(P([(56,8),(22,56),(46,56),(38,92),(78,40),(54,40),(64,8)]),fill=Wc)
        for y in (30,50,70): d.line(P([(6,y),(18,y)]),fill=Wc,width=int(5*u))
    elif kind=='cross':
        d.arc((14*u,24*u,94*u,124*u),200,300,fill=Wc,width=int(8*u))
        d.polygon(P([(62,14),(86,24),(62,36)]),fill=Wc); d.ellipse((8*u,66*u,28*u,86*u),fill=Wc)
    elif kind=='shield':
        d.polygon(P([(50,8),(86,20),(84,52),(50,92),(16,52),(14,20)]),fill=Wc)
        d.line(P([(32,50),(46,64),(70,36)]),fill=(214,20,28,255),width=int(8*u),joint='curve')
    elif kind=='duel':
        d.polygon(P([(6,40),(36,40),(36,28),(52,50),(36,72),(36,60),(6,60)]),fill=Wc)
        d.polygon(P([(94,40),(64,40),(64,28),(48,50),(64,72),(64,60),(94,60)]),fill=Wc)
    elif kind=='target':
        d.ellipse((14*u,14*u,86*u,86*u),outline=Wc,width=int(7*u)); d.ellipse((36*u,36*u,64*u,64*u),fill=Wc)
        for a,b_ in (((50,2),(50,22)),((50,78),(50,98)),((2,50),(22,50)),((78,50),(98,50))): d.line(P([a,b_]),fill=Wc,width=int(7*u))
    return im.resize((S,S),Image.LANCZOS)
def cam_frame(d,q,x,y,w,h):
    if q<=0: return
    d.rounded_rectangle((x,y,x+w,y+h),16,fill=(0,0,0,int(120*q)),outline=(255,255,255,int(150*q)),width=3)
    L=int(min(w,h)*0.16)
    for (ax,ay,sx,sy) in ((x,y,1,1),(x+w,y,-1,1),(x,y+h,1,-1),(x+w,y+h,-1,-1)):
        d.line((ax+sx*6,ay+sy*6,ax+sx*L,ay+sy*6),fill=RED+(int(255*q),),width=5); d.line((ax+sx*6,ay+sy*6,ax+sx*6,ay+sy*L),fill=RED+(int(255*q),),width=5)
def notes_scene(tag,title,photo,items,D,chips=None,cy=.2,icons=None,badge=None):
    pc=rcard(photo,520,760,28,RED,5,cy); F=M(34,'Bold'); MW=900
    blocks=[wrap(s,F,MW) for s in items]; hs=[len(b)*46+52 for b in blocks]
    ys=[]; y=300 if chips else 250
    for h in hs: ys.append(y); y+=h+22
    ICN=[icon(k_,58) for k_ in icons] if icons else []
    bdg=tile(FRO,110,0,(20,40,80),18) if badge else None
    n=len(items); T0=[1.4+k*((D-4.5)/max(1,n)) for k in range(n)]
    def render(t,f):
        im=bg.frame(f).convert('RGB'); header(im,t,tag,title,84); d=ImageDraw.Draw(im,'RGBA')
        p=eo3(prog(t,0.6,1.3)); oy=250+int((1-p)*60)+int(6*math.sin(t*1.4)); pst(im,pc,(100,oy),p)
        if bdg is not None: pst(im,bdg,(100+520-bdg.width-18,oy+18),p)
        if chips:
            x=700
            for k,tx in enumerate(chips):
                q=back(prog(t,0.9+k*0.2,1.5+k*0.2)); w=int(d.textlength(tx,font=M(26,'ExtraBold')))+40
                if q>0.02:
                    sc=clamp(q); d.rounded_rectangle((x,236,x+int(w*sc),288),26,fill=(214,20,28,230))
                    if sc>.9: d.text((x+w//2,262),tx,font=M(26,'ExtraBold'),fill=WHITE,anchor='mm')
                x+=w+14
        for k,(bl,h) in enumerate(zip(blocks,hs)):
            q=eo3(prog(t,T0[k],T0[k]+0.6))
            if q<=0: continue
            yy=ys[k]+int((1-q)*40); x=700
            d.rounded_rectangle((x,yy,x+1120,yy+h),20,fill=(255,255,255,int(22*q)),outline=(255,255,255,int(60*q)),width=2)
            d.rounded_rectangle((x,yy,x+10,yy+h),5,fill=YEL+(int(255*q),))
            d.ellipse((x+26,yy+h//2-36,x+98,yy+h//2+36),fill=RED+(int(255*q),))
            if icons: pst(im,ICN[k],(x+62-29,yy+h//2-29),q)
            else: d.text((x+62,yy+h//2+2),str(k+1),font=A(34),fill=WHITE+(int(255*q),),anchor='mm')
            for li,ln in enumerate(bl): d.text((x+120,yy+28+li*46+22),ln,font=F,fill=WHITE+(int(255*q),),anchor='lm')
        return finish(im,t,D)
    return D,render
def S5a():
    return notes_scene('FARÈS GHEDJEMİS','PROFİL VE HÜCUM',F1,
        ['Sol ayaklı. Sağ ayağını da etkili kullanabiliyor.',
         'Çok rahat adam geçebiliyor. Özellikle içeri kat etmesi her an bir tehdit oluyor.',
         'İlk kontrol ve topla ivmelenmesi aradığımız bir tipte.',
         'Sağıyla etkili ortalar çıkarabiliyor.'],13.0,['FROSİNONE','24 YAŞ','SAĞ KANAT','SOL AYAKLI'],.18,['boot','dribble','bolt','cross'],True)
def S5b():
    return notes_scene('FARÈS GHEDJEMİS','SAVUNMA, PRES VE FİZİK',F2,
        ['Savunma katkısı gayet iyi. Bek kovalamaktan kaçınmıyor. Dimarco’yu özellikle Inter maçında rahat kolay kolay bırakmadı.',
         'Fiziksel olarak ikili mücadelelerden kaçmayan bir oyuncu.',
         'Kurnaz bir oyuncu. Takımı pres yaptığında kurnazlığıyla beraber yerinde doğru pozisyon alarak top kesmesi ve bunun sonucunda pozisyona girmesi ya da pozisyona sokması rakibi gerçekten zorluyor.'],
        15.0,None,.2,['shield','duel','target'],True)

# ---------------- 5c) ZAYIF YAN HARİTASI ----------------
def S5c():
    D=16.0; PW,PH=1560,500; PX,PY=180,225
    pit=pitchimg(PW,PH,9); av=avatar(AV['GHE'],104,(255,255,255))
    sent=['Ancak 1. bölgeden 2. bölgeye geçişlerde ya da özellikle 2. ve 3. bölgeye genişlerken sırtı dönük top aldığında rahat top kaybedebiliyor.','Bu yüzden takımına sıkıntı yaşattığı oldu.']
    F=M(36,'ExtraBold'); lines=wrap(sent[0],F,1560)+wrap(sent[1],F,1560)
    def P(x,y): return (PX+x*PW,PY+y*PH)
    PATH=[P(.14,.5),P(.40,.36),P(.66,.84)]
    def dash(d,a,b,p,col,w=6):
        n=int(math.hypot(b[0]-a[0],b[1]-a[1])/26)+1
        for i in range(n):
            s=i/n
            if s>p: break
            e=min(p,(i+.55)/n); d.line((a[0]+(b[0]-a[0])*s,a[1]+(b[1]-a[1])*s,a[0]+(b[0]-a[0])*e,a[1]+(b[1]-a[1])*e),fill=col,width=w)
    def render(t,f):
        im=bg.frame(f).convert('RGB'); header(im,t,'FARÈS GHEDJEMİS','ZAYIF YANI',90); d=ImageDraw.Draw(im,'RGBA')
        p=eo3(prog(t,0.8,1.5)); pst(im,pit,(PX,PY+int((1-p)*40)),p)
        if p>.9:
            for k in range(3):
                zx=PX+k*PW//3; q=eo3(prog(t,1.5+k*0.25,2.1+k*0.25))
                if k==1: d.rectangle((zx+2,PY+6,zx+PW//3-2,PY+PH-6),fill=(255,214,0,int(30*q)))
                if k>0: d.line((zx,PY+8,zx,PY+PH-8),fill=(255,255,255,int(150*q)),width=3)
                d.text((zx+PW//6,PY+34),f'{k+1}. BÖLGE',font=A(44),fill=(255,255,255,int(210*q)),anchor='mm')
            q=eo3(prog(t,2.2,2.8)); d.line((PX+60,PY+PH-30,PX+360,PY+PH-30),fill=(255,255,255,int(200*q)),width=5); d.polygon([(PX+360,PY+PH-44),(PX+392,PY+PH-30),(PX+360,PY+PH-16)],fill=(255,255,255,int(200*q)))
            d.text((PX+410,PY+PH-30),'HÜCUM YÖNÜ',font=M(24,'ExtraBold'),fill=(255,255,255,int(200*q)),anchor='lm')
            p1=prog(t,3.0,4.4); dash(d,PATH[0],PATH[1],p1,(255,255,255,230))
            p2=prog(t,6.2,7.8); dash(d,PATH[1],PATH[2],p2,(255,214,0,230))
            for pt,tt in ((PATH[0],2.8),(PATH[1],4.2)):
                q=back(prog(t,tt,tt+.5));
                if q>0.02: r=int(15*clamp(q)); d.ellipse((pt[0]-r,pt[1]-r,pt[0]+r,pt[1]+r),fill=(255,255,255,255),outline=(10,10,10,255),width=3)
            qa=back(prog(t,5.8,6.5))
            if qa>0.02:
                x,y=PATH[2]; s=clamp(qa); a_=avatar(AV['GHE'],int(104*s)+2,(255,214,0)); pst(im,a_,(x-a_.width//2,y-a_.height//2))
            # rakip
            qr=back(prog(t,7.4,8.0))
            if qr>0.02:
                x,y=PATH[2][0]+80,PATH[2][1]-70; r=int(26*clamp(qr)); d.ellipse((x-r,y-r,x+r,y+r),fill=(40,40,120,255),outline=(255,255,255,255),width=3)
                if qr>.9: d.text((x,y+44),'RAKİP',font=M(18,'ExtraBold'),fill=WHITE,anchor='mm')
            # top kaybı X
            for (cx,cy),t0,lab in (((PATH[1][0]+10,PATH[1][1]-70),4.6,'GEÇİŞTE TOP KAYBI'),((PATH[2][0]-10,PATH[2][1]-110),8.2,'SIRTI DÖNÜK TOP KAYBI')):
                q=back(prog(t,t0,t0+.5))
                if q>0.02:
                    s=clamp(q); r=int(24*s); k=(t-t0)%1.2/1.2 if t>t0+.6 else 0
                    d.line((cx-r,cy-r,cx+r,cy+r),fill=RED+(255,),width=9); d.line((cx-r,cy+r,cx+r,cy-r),fill=RED+(255,),width=9)
                    if k>0: rr=int(30+34*k); d.ellipse((cx-rr,cy-rr,cx+rr,cy+rr),outline=RED+(int(220*(1-k)),),width=4)
                    if s>.9:
                        w=int(d.textlength(lab,font=M(22,'ExtraBold')))+30; lx=cx-r-24-w//2; ly=cy
                        d.rounded_rectangle((lx-w//2,ly-20,lx+w//2,ly+20),12,fill=RED+(255,)); d.text((lx,ly),lab,font=M(22,'ExtraBold'),fill=WHITE,anchor='mm')
        q=eo3(prog(t,9.6,10.4))
        if q>0:
            d.rounded_rectangle((180,760,1740,1030),24,fill=(14,14,16,int(235*q)),outline=YEL+(int(255*q),),width=4)
            for li,ln in enumerate(lines): d.text((220,810+li*58),ln,font=F,fill=WHITE+(int(255*q),),anchor='lm')
        return finish(im,t,D)
    return D,render

# ---------------- 6) MUHTEMEL 11 + YEDEKLER ----------------
def S6():
    D=16.0; PX,PY,PW,PH=90,235,1270,790
    P=[('NÜBEL','KALECİ',.07,.5),('OUATTARA','SOL BEK',.27,.12),('EMİRHAN','SOL STOPER',.21,.38),('DJALÓ','SAĞ STOPER',.21,.62),('MURILLO','SAĞ BEK',.27,.86),
       ('SALİH ÖZCAN','ÖN LİBERO',.40,.5),('ORKUN','SOL İÇ',.54,.33),('OLAITAN','SAĞ İÇ',.54,.67),('TROSSARD','SOL KANAT',.69,.12),('GHEDJEMİS','SAĞ KANAT',.69,.87),('VLAHOVIĆ','FORVET',.85,.5)]
    LINES=[[0],[1,2,3,4],[5],[6,7],[8,9],[10]]; LS=[0.9,3.4,6.0,7.2,8.6,10.0]; T0={}
    for li,g in enumerate(LINES):
        for k,i in enumerate(g): T0[i]=LS[li]+k*0.12
    AVP={}
    for nm,*_ in P:
        if nm=='GHEDJEMİS': AVP[nm]=avatar(AV['GHE'],96,(255,214,0))
        else:
            fp=PHD+nm+'.png'
            AVP[nm]=avatar(Image.open(fp).convert('RGB'),96,(255,255,255)) if os.path.exists(fp) else initial_av(nm,96,RED)
    pit=pitchimg(PW,PH,8); bav={}
    _m={'ČERNÝ':'CER','RASHICA':'RAS','POKU':'POK','İLHAN':'Fakılı','SEMİH':'SEMİH','MİRETTİ':'MİRETTİ','NDİDİ':'NDİDİ','YASİN':'YASİN','ÜMİT':'ÜMİT','RIDVAN':'RIDVAN','DOĞAN':'DOĞAN'}
    for _g,_ns in BENCH:
        for _n in _ns:
            if _n in _m: bav[_n]=avatar(AV[_m[_n]],52)
            elif os.path.exists(PHD+_n+'.png'): bav[_n]=avatar(Image.open(PHD+_n+'.png').convert('RGB'),52)
            else: bav[_n]=initial_av(_n,52,RED)
    def pos(i): return (PX+P[i][2]*PW,PY+P[i][3]*PH)
    def render(t,f):
        im=bg.frame(f).convert('RGB'); header(im,t,'BEŞİKTAŞ','MUHTEMEL 11’İNDEKİ YERİ?',86); d=ImageDraw.Draw(im,'RGBA')
        pc=back(prog(t,0.6,1.2))
        if pc>0.01:
            cw=int(250*clamp(pc)); d.rounded_rectangle((W-90-cw,46,W-90,126),18,fill=RED)
            if pc>.9: d.text((W-90-125,86),'4-1-4-1',font=A(56),fill=WHITE,anchor='mm')
        pp=eo3(prog(t,0.3,1.2)); pst(im,pit,(PX,PY+int(30*(1-pp))),pp)
        for i,(nm,role,_,_) in enumerate(P):
            p=prog(t,T0[i],T0[i]+0.6)
            if p<=0: continue
            s=max(0.01,back(p)); x,y=pos(i); a_=AVP[nm]; r=int(a_.width*s)
            if r>2: a2=a_.resize((r,r),Image.LANCZOS); pst(im,a2,(x-r//2,y-r//2))
            if p>0.5:
                q=clamp((p-0.5)*2); nf=A(26); tw_=int(d.textlength(nm,font=nf))+24
                d.rounded_rectangle((x-tw_/2,y+54,x+tw_/2,y+92),10,fill=(10,10,10,int(225*q))); d.text((x,y+74),nm,font=nf,fill=(255,255,255,int(255*q)),anchor='mm')
                rf=M(15,'ExtraBold'); rw=int(d.textlength(role,font=rf))+18; d.rectangle((x-rw/2,y+96,x+rw/2,y+120),fill=YEL+(int(255*q),)); d.text((x,y+108),role,font=rf,fill=(10,10,10,int(255*q)),anchor='mm')
        pv=prog(t,11.0,11.8)
        if pv>0:
            x,y=pos(9); k=(t-11.0)%1.4/1.4; rr=int(54+56*k); d.ellipse((x-rr,y-rr,x+rr,y+rr),outline=YEL+(int(220*(1-k)*clamp(pv)),),width=5)
        # yedekler paneli
        qp=eo3(prog(t,11.8,12.6))
        if qp>0:
            ox=1400; oy=250
            d.rounded_rectangle((ox,oy,ox+430,oy+780),24,fill=(14,14,16,int(235*qp)),outline=(255,255,255,int(70*qp)),width=2)
            d.text((ox+26,oy+44),'YEDEKLER',font=A(48),fill=WHITE+(int(255*qp),),anchor='lm')
            for gi,(gn,names) in enumerate(BENCH):
                gy=oy+96+gi*97; on=gn=='SAĞ KANAT'
                d.rectangle((ox+26,gy,ox+36,gy+78),fill=(YEL if on else (214,20,28))+(int(255*qp),))
                d.text((ox+52,gy+14),gn,font=M(20,'ExtraBold'),fill=(YEL if on else GREY)+(int(255*qp),),anchor='lm')
                if not names: d.rounded_rectangle((ox+52,gy+34,ox+300,gy+72),12,outline=(255,255,255,int(80*qp)),width=2); d.text((ox+176,gy+53),'—',font=M(22,'Bold'),fill=(255,255,255,int(100*qp)),anchor='mm')
                else:
                    xx=ox+52
                    for nme in names:
                        w=int(d.textlength(nme,font=M(17,'ExtraBold')))+14; a_=bav.get(nme)
                        if a_: pst(im,a_.resize((40,40),Image.LANCZOS),(xx,gy+32),qp)
                        d.text((xx+20,gy+76),nme,font=M(14,'ExtraBold'),fill=WHITE+(int(255*qp),),anchor='mm'); xx+=max(w,60)+8
        footer(im,'Tahmini diziliş')
        return finish(im,t,D)
    return D,render

# ---------------- 7) SON SÖZ ----------------
def lower_third(d,x,y,q,txt='SEFER İPÇİ',sub='FUTBOL & SPOR'):
    if q<=0: return
    f1=A(40); f2=M(22,'ExtraBold'); w1=int(d.textlength(txt,font=f1))+40; w2=int(d.textlength(sub,font=f2))+36
    ww=int((w1+w2)*q)
    d.rounded_rectangle((x,y,x+w1,y+62),12,fill=(214,20,28,int(245*q)))
    d.rounded_rectangle((x+w1-14,y+10,x+w1+w2,y+52),10,fill=(14,14,16,int(230*q)))
    d.text((x+w1//2-6,y+32),txt,font=f1,fill=(255,255,255,int(255*q)),anchor='mm')
    d.text((x+w1+w2//2-6,y+32),sub,font=f2,fill=(255,214,0,int(255*q)),anchor='mm')
CAM=(90,236,900,506)
CAMR=(70,76,830,1000)
def cam_box(im,q):
    if q<=0: return
    x0,y0,x1,y1=CAMR; lay=Image.new('RGBA',(x1-x0+40,y1-y0+40),(0,0,0,0)); ld=ImageDraw.Draw(lay)
    ld.rounded_rectangle((20,26,x1-x0+20,y1-y0+26),30,fill=(0,0,0,120))
    lay=lay.filter(ImageFilter.GaussianBlur(12)); pst(im,lay,(x0-20,y0-20),q)
    d=ImageDraw.Draw(im,'RGBA'); d.rounded_rectangle(CAMR,28,fill=(18,18,20,int(255*q)),outline=(214,20,28,int(255*q)),width=7)
def finish_nologo(im,t,D):
    k=min(prog(t,0,0.3),1-prog(t,D-0.4,D)); return Image.blend(Image.new('RGB',(W,H),(0,0,0)),im,k)
KAPAK=None
def kapak_card():
    global KAPAK
    if KAPAK is None:
        k=Image.open(CIKTI+'GH_Kapak.png').convert('RGBA').resize((1000,563),Image.LANCZOS)
        k.putalpha(rr_mask(1000,563,22)); sh=Image.new('RGBA',(1060,623),(0,0,0,0)); ImageDraw.Draw(sh).rounded_rectangle((30,40,1030,603),24,fill=(0,0,0,150))
        sh=sh.filter(ImageFilter.GaussianBlur(14)); sh.alpha_composite(k,(30,30)); KAPAK=sh
    return KAPAK
def S16():
    D=35.0
    def render(t,f):
        im=bg.frame(f).convert('RGB')
        cam_box(im,eo3(prog(t,0.2,0.8)))
        p=eo3(prog(t,0.4,1.2)); kc=kapak_card(); pst(im,kc,(850+int((1-p)*400),50),p)
        return finish_nologo(im,t,D)
    return D,render
def S7():
    D=float(os.environ.get('SD','32')); F=M(40,'Bold'); MW=1040; lines=wrap(YORUM,F,MW)
    pc=rcard(F2,480,640,28,RED,5,.2)
    def render(t,f):
        im=bg.frame(f).convert('RGB'); header(im,t,'FARÈS GHEDJEMİS','SON SÖZ',96); d=ImageDraw.Draw(im,'RGBA')
        p=eo3(prog(t,0.6,1.3)); pst(im,pc,(100,260+int((1-p)*60)+int(5*math.sin(t*1.4))),p)
        qp=eo3(prog(t,0.9,1.6)); d.rounded_rectangle((680,250,1830,860),26,fill=(255,255,255,int(20*qp)),outline=(255,255,255,int(60*qp)),width=2)
        d.text((706,300),'“',font=A(150),fill=YEL+(int(255*qp),),anchor='lm')
        nshow=(t-1.6)*float(os.environ.get('SW','2.4')); k=0
        for li_,ln in enumerate(lines):
            x=720
            for w_ in ln.split(' '):
                a_=clamp(nshow-k); k+=1
                if a_>0: d.text((x,370+li_*60),w_,font=F,fill=WHITE+(int(255*a_),),anchor='lm')
                x+=int(F.getlength(w_+' '))
        tc=float(os.environ.get('SC','28')); qc=eo3(prog(t,tc,tc+0.8))
        if qc>0:
            d.rounded_rectangle((680,890,1830,1010),26,fill=RED+(int(255*qc),)); d.text((1255,950),'Sen ne düşünüyorsun? Yorumlara yaz.',font=A(52),fill=WHITE+(int(255*qc),),anchor='mm')
        return finish(im,t,D)
    return D,render

# ---------------- 8) SIRADAKİ VİDEOLAR ----------------
def S8():
    D=8.0
    def render(t,f):
        im=bg.frame(f).convert('RGB'); header(im,t,'YAKINDA','DİĞER POZİSYONLAR İÇİN MUHTEMEL TRANSFERLER',76); d=ImageDraw.Draw(im,'RGBA')
        for k,tx in enumerate(['STOPER','ORTA SAHA']):
            q=back(prog(t,1.0+k*0.4,1.7+k*0.4))
            if q<=0.02: continue
            s=clamp(q); w=560; h=int(300*s); cx=660+k*600; cy=520
            d.rounded_rectangle((cx-w//2,cy-h//2,cx+w//2,cy+h//2),28,fill=(255,255,255,28),outline=YEL+(255,),width=5)
            if s>.9: d.text((cx,cy-10),tx,font=A(84),fill=WHITE,anchor='mm'); d.text((cx,cy+70),'ANALİZ VİDEOSU',font=M(24,'ExtraBold'),fill=GREY,anchor='mm')
        q=eo3(prog(t,3.4,4.2))
        d.text((960,830),'Gündemdeki isimler ayrı videolarda',font=M(44,'ExtraBold'),fill=WHITE+(int(255*q),),anchor='mm')
        q2=eo3(prog(t,4.4,5.0)); d.rounded_rectangle((760,890,1160,970),22,fill=RED+(int(255*q2),)); d.text((960,930),'TAKİPTE KAL',font=A(50),fill=WHITE+(int(255*q2),),anchor='mm')
        return finish(im,t,D)
    return D,render


# ---------------- ARMALAR (arka plansız) ----------------
ARM_BJK=Image.open(PHD+'BJK_ARMA.png').convert('RGBA'); ARM_FRO=Image.open(PHD+'FRO_ARMA.png').convert('RGBA')
def arm(img,h):
    return img.resize((int(img.width*h/img.height),h),Image.LANCZOS)
def glowtxt(im,xy,t,font,fill,anchor='mm',alpha=1.0,shadow=True):
    d=ImageDraw.Draw(im,'RGBA')
    if shadow: d.text((xy[0]+5,xy[1]+7),t,font=font,fill=(0,0,0,int(200*alpha)),anchor=anchor)
    d.text(xy,t,font=font,fill=fill[:3]+(int(255*alpha),),anchor=anchor)

# ---------------- 00) KANCALI GİRİŞ ----------------
def S0():
    D=10.0
    pc=rcard(F1,560,740,30,YEL,6,.15); bj=arm(ARM_BJK,300); la=tile(SERA,150,10); lb=tile(SERB,150,10)
    def render(t,f):
        im=bg.frame(f).convert('RGB'); d=ImageDraw.Draw(im,'RGBA')
        # bölüm 1: fiyat sorusu
        if t<3.3:
            p=eo3(prog(t,0.1,0.7)); out=1-eo3(prog(t,2.9,3.3)); a=p*out
            z=1.0+0.06*t/3.3; c=pc.resize((int(pc.width*z),int(pc.height*z)),Image.LANCZOS)
            pst(im,c,(1420-c.width//2,560-c.height//2+int((1-p)*60)),a)
            q=back(prog(t,0.5,1.1))
            if q>0.02:
                s_=clamp(q); glowtxt(im,(560,420),'15-20 MİLYON',A(int(150*(0.6+0.4*s_))),YEL,alpha=a)
            q2=eo3(prog(t,1.2,1.7))
            if q2>0: glowtxt(im,(560,580),'EURO EDER Mİ?',A(110),WHITE,alpha=q2*out)
        # bölüm 2: rakamlar
        elif t<6.6:
            tt=t-3.3; out=1-eo3(prog(tt,2.9,3.3))
            for k,(lg,num,lab,x) in enumerate(((lb,15,'GOL · SERIE B 2025-26',560),(la,4,'ASİST · SERIE A 2026-27',1360))):
                p=eo3(prog(tt,0.1+k*0.35,0.7+k*0.35)); a=p*out
                if a<=0: continue
                pst(im,lg,(x-lg.width//2,250+int((1-p)*40)),a)
                q=eo3(prog(tt,0.3+k*0.35,1.6+k*0.35))
                glowtxt(im,(x,560),str(round(num*q)),A(230),YEL if k==0 else WHITE,alpha=a)
                glowtxt(im,(x,720),lab,M(34,'ExtraBold'),WHITE,alpha=a,shadow=False)
            pv=eo3(prog(tt,0.6,1.2))*out
            d.rounded_rectangle((955,300,965,780),5,fill=(255,255,255,int(60*pv)))
        # bölüm 3: soru
        else:
            tt=t-6.6; p=back(prog(tt,0.1,0.7))
            if p>0.02:
                s_=clamp(p); b2=bj.resize((max(2,int(bj.width*s_)),max(2,int(bj.height*s_))),Image.LANCZOS); pst(im,b2,(960-b2.width//2,330-b2.height//2))
            q=eo3(prog(tt,0.5,1.0)); glowtxt(im,(960,600),'BEŞİKTAŞ’IN ARADIĞI',A(110),WHITE,alpha=q)
            q2=eo3(prog(tt,0.8,1.3)); glowtxt(im,(960,730),'SAĞ KANAT MI?',A(130),YEL,alpha=q2)
            ql=eo3(prog(tt,1.2,1.9)); d.rounded_rectangle((960-int(420*ql),815,960+int(420*ql),825),5,fill=RED+(255,))
        return finish(im,t,D)
    return D,render

# ---------------- 04b) ČERNÝ KARŞILAŞTIRMA ----------------
KIYAS=[('GOL',2,3,0),('ASİST',4,1,0),('ŞUT',41,17,0),('İSABET ORANI',17/41*100,9/17*100,0),
 ('G+A / 90 DK',6/953*90,4/710*90,2),('ŞUT / 90 DK',41/953*90,17/710*90,1)]
KIYAS_NOT='Farklı ligler · Ghedjemis: Serie A, 953 dk (Inter maçı dahil) · Černý: Süper Lig, 710 dk'
def S4b():
    D=14.0
    ag=avatar(AV['GHE2'],150,(255,214,0)); ac=avatar(AV['CER'],150,(255,255,255)); fr=arm(ARM_FRO,90); bj=arm(ARM_BJK,96)
    def render(t,f):
        im=bg.frame(f).convert('RGB'); header(im,t,'KARŞILAŞTIRMA','GHEDJEMİS mi, ČERNÝ mi?',90); d=ImageDraw.Draw(im,'RGBA')
        ph=eo3(prog(t,0.7,1.3))
        pst(im,ag,(560-ag.width//2,215),ph); pst(im,ac,(1360-ac.width//2,215),ph)
        pst(im,fr,(560+95,240),ph); pst(im,bj,(1360-95-bj.width,236),ph)
        glowtxt(im,(560,400),'GHEDJEMİS',A(52),YEL,alpha=ph,shadow=False); glowtxt(im,(1360,400),'ČERNÝ',A(52),WHITE,alpha=ph,shadow=False)
        glowtxt(im,(560,440),'Serie A · Frosinone',M(22,'Bold'),GREY,alpha=ph,shadow=False); glowtxt(im,(1360,440),'Süper Lig · Beşiktaş',M(22,'Bold'),GREY,alpha=ph,shadow=False)
        for k,(lab,a,b,dec) in enumerate(KIYAS):
            y=490+k*86; t0=1.4+k*0.75; p=eo3(prog(t,t0,t0+0.5))
            if p<=0: continue
            d.text((960,y+24),lab,font=M(26,'ExtraBold'),fill=WHITE+(int(255*p),),anchor='mm')
            mx=max(a,b); q=eo3(prog(t,t0+0.2,t0+1.2)); MW=480
            la=int(MW*a/mx*q); lb=int(MW*b/mx*q)
            ca=(255,214,0,255) if a>b else (120,120,128,255); cb=(255,214,0,255) if b>a else (120,120,128,255)
            if a==b: ca=cb=(200,200,205,255)
            d.rounded_rectangle((800-max(la,4),y+2,800,y+46),22,fill=ca); d.rounded_rectangle((1120,y+2,1120+max(lb,4),y+46),22,fill=cb)
            fa=f'%{round(a*q)}' if 'ORANI' in lab else fmt(a*q,dec); fb=f'%{round(b*q)}' if 'ORANI' in lab else fmt(b*q,dec)
            d.text((800-max(la,4)-18,y+25),fa,font=A(44),fill=WHITE+(int(255*p),),anchor='rm'); d.text((1120+max(lb,4)+18,y+25),fb,font=A(44),fill=WHITE+(int(255*p),),anchor='lm')
        pn=eo3(prog(t,6.5,7.2))
        if pn>0: d.text((960,1030),KIYAS_NOT,font=M(21,'Bold'),fill=GREY+(int(255*pn),),anchor='mm')
        return finish(im,t,D)
    return D,render

# ---------------- 11) BİTİŞ EKRANI ----------------
def S11():
    D=20.0
    def render(t,f):
        im=bg.frame(f).convert('RGB'); d=ImageDraw.Draw(im,'RGBA')
        cam_box(im,eo3(prog(t,0.2,0.8)))
        p=eo3(prog(t,0.4,1.1))
        d.text((880,96+int((1-p)*20)),'İZLEDİĞİN İÇİN',font=A(86),fill=WHITE+(int(255*p),),anchor='la')
        d.text((880,196+int((1-p)*20)),'TEŞEKKÜRLER',font=A(86),fill=YEL+(int(255*p),),anchor='la')
        d.text((884,336),'SEFER İPÇİ · FUTBOL & SPOR',font=M(28,'ExtraBold'),fill=(255,255,255,int(200*p)),anchor='la')
        q=eo3(prog(t,0.8,1.5)); x0,y0,w0,h0=880,430,600,338
        d.rounded_rectangle((x0,y0,x0+w0,y0+h0),22,fill=(0,0,0,int(110*q)),outline=(255,255,255,int(170*q)),width=4)
        d.text((x0+w0//2,y0+h0+44),'SIRADAKİ VİDEO',font=A(46),fill=WHITE+(int(255*q),),anchor='mm')
        return finish(im,t,D)
    return D,render

# ---------------- MAÇTAN KESİTLER: FROSİNONE 5-1 LECCE ----------------
ARM_LEC=Image.open(PHD+'LEC_ARMA.png').convert('RGBA')
UP=GIRDILER
GMARK={'88443e34':(1070,292,-1,0.25),'66c89458':(1225,392,-1,0.15),'921629a3':(1217,292,-1,0.45),'f07a4bda':(1305,322,-1,0.35)}
KESIT=[  # (etiket, dakika, [kareler], not)
 ('POZİSYON 1',"1'",['8eadff23'],'Raimondo’nun ortasına Ghedjemis vuruyor, Falcone kurtarıyor'),
 ('POZİSYON 2',"8'",['88443e34','ed947d9d'],''),
 ('POZİSYON 3',"9'",['4a5d8638','12d6f07a'],'Ghedjemis kadrajda yok ama kaleci korneri alır almaz fırlıyor'),
 ('POZİSYON 4',"14'",['37f324a6','d36413b9'],'Kapılan topta yine savunma arkasına koşu, kaleci çıkıp taca atıyor'),
 ('POZİSYON 5',"15'",['66c89458'],'Bekin görüş alanı dışından koşu: yine savunması zor bir pozisyon'),
 ('POZİSYON 6 · ASİST',"25'",['921629a3','f07a4bda','3a2414e7'],'Bire bir, iki oyuncuyu prese tutup boştaki Cichella’yı buluyor'),
]
def S12():
    D=7.0; fr=arm(ARM_FRO,260); lc=arm(ARM_LEC,260)
    def render(t,f):
        im=bg.frame(f).convert('RGB'); header(im,t,'MAÇTAN KESİTLER','FROSİNONE – LECCE',96); d=ImageDraw.Draw(im,'RGBA')
        for k,(a_,x) in enumerate(((fr,620),(lc,1300))):
            p=back(prog(t,0.6+k*0.25,1.2+k*0.25))
            if p>0.02:
                s_=clamp(p); b=a_.resize((max(2,int(a_.width*s_)),max(2,int(a_.height*s_))),Image.LANCZOS); pst(im,b,(x-b.width//2,560-b.height//2))
        q=back(prog(t,1.3,1.9))
        if q>0.02: glowtxt(im,(960,560),'5 - 1',A(int(170*clamp(q))),WHITE)
        q2=eo3(prog(t,1.9,2.5))
        d.text((960,770),'29 Ekim 2026  ·  Serie A, 9. hafta',font=M(32,'Bold'),fill=GREY+(int(255*q2),),anchor='mm')
        q3=back(prog(t,2.5,3.1))
        if q3>0.02:
            w=520; d.rounded_rectangle((960-w//2,830,960+w//2,910),22,fill=(255,214,0,int(255*clamp(q3))))
            if q3>0.9: d.text((960,871),'GHEDJEMİS: 1 ASİST',font=A(52),fill=(10,10,10),anchor='mm')
        return finish(im,t,D)
    return D,render
def S13():
    SEG=[]; T=0
    KD=[float(x) for x in os.environ['KDUR'].split(',')] if os.environ.get('KDUR') else None
    for ki,(lab,mn,frames,note) in enumerate(KESIT):
        per=3.2 if len(frames)>1 else 5.0
        if KD: per=KD[ki]/len(frames)
        imgs=[]; marks=[]
        for fr in frames:
            src=Image.open(UP+fr+'-image.png').convert('RGB'); imgs.append(cover(src,W,H,.5,.5))
            if fr in GMARK:
                gx,gy,dx,dy=GMARK[fr]; r=max(W/src.width,H/src.height); ox=(src.width*r-W)/2; oy=(src.height*r-H)/2
                marks.append((gx*r-ox,gy*r-oy,dx,dy))
            else: marks.append(None)
        imgs=(imgs,marks)
        dur=per*len(frames) if len(frames)>1 else per
        SEG.append((T,dur,lab,mn,imgs,note)); T+=dur
    D=T
    def frame_of(seg,tt):
        t0,dur,lab,mn,(imgs,_m),note=seg; n=len(imgs); per=dur/n; i=min(n-1,int(tt/per)); lt=tt-i*per
        z=1.0+0.05*(lt/per); a=imgs[i]
        bw,bh=int(W/z),int(H/z); x=(W-bw)//2; y=(H-bh)//2
        out=a.crop((x,y,x+bw,y+bh)).resize((W,H),Image.BILINEAR)
        if i>0 and lt<0.35:
            pb=imgs[i-1]; out=Image.blend(pb.crop((int((W-W/1.05)/2),int((H-H/1.05)/2),int((W+W/1.05)/2),int((H+H/1.05)/2))).resize((W,H),Image.BILINEAR),out,lt/0.35)
        return out
    def render(t,f):
        for seg in SEG:
            if seg[0]<=t<seg[0]+seg[1] or seg is SEG[-1]: cur=seg; break
        t0,dur,lab,mn,(imgs,marks),note=cur; tt=min(t-t0,dur-1e-3)
        im=frame_of(cur,tt); d=ImageDraw.Draw(im,'RGBA')
        n=len(imgs); per=dur/n; i=min(n-1,int(tt/per)); lt=tt-i*per; mk=marks[i]
        if mk:
            z=1.0+0.05*(lt/per); px=(mk[0]-W/2)*z+W/2; py=(mk[1]-H/2)*z+H/2
            q=back(prog(lt,0.35,0.85)); s_=clamp(q)
            if s_>0.02:
                R=int(78*s_); d.ellipse((px-R,py-R,px+R,py+R),outline=(255,214,0,255),width=6)
                pulse=(lt*1.2)%1.0; R2=int(R+14+30*pulse); d.ellipse((px-R2,py-R2,px+R2,py+R2),outline=(255,214,0,int(160*(1-pulse))),width=3)
                ql=eo3(prog(lt,0.6,1.0)); lf=A(34); lw=int(d.textlength('GHEDJEMİS',font=lf))+30
                d.rounded_rectangle((px-lw//2,py-R-62,px+lw//2,py-R-16),12,fill=(255,214,0,int(240*ql))); d.text((px,py-R-38),'GHEDJEMİS',font=lf,fill=(10,10,10,int(255*ql)),anchor='mm')
                qa=eo3(prog(lt,0.9,1.6))
                if qa>0:
                    L=170*qa; nx_=mk[2]; ny_=mk[3]; nn=math.hypot(nx_,ny_); nx_/=nn; ny_/=nn
                    sx,sy=px+nx_*(R+10),py+ny_*(R+10); ex,ey=sx+nx_*L,sy+ny_*L
                    d.line((sx,sy,ex,ey),fill=(255,255,255,235),width=7)
                    if qa>0.6:
                        a1=math.atan2(ny_,nx_); hl=26
                        d.polygon([(ex+math.cos(a1)*hl,ey+math.sin(a1)*hl),(ex+math.cos(a1+2.4)*hl,ey+math.sin(a1+2.4)*hl),(ex+math.cos(a1-2.4)*hl,ey+math.sin(a1-2.4)*hl)],fill=(255,255,255,235))
        if tt<0.3 and cur is not SEG[0]:
            k=1-tt/0.3; d.rectangle((0,0,W,H),fill=(0,0,0,int(200*k)))
        # alt etiket
        p=eo3(prog(tt,0.1,0.5)); tf=A(46); w1=int(d.textlength(lab,font=tf))+48; w2=int(d.textlength(mn,font=tf))+44
        x0=W//2-(w1+w2)//2; y0=930+int((1-p)*40)
        d.rounded_rectangle((x0,y0,x0+w1,y0+76),16,fill=(214,20,28,int(240*p)))
        d.text((x0+w1//2,y0+39),lab,font=tf,fill=(255,255,255,int(255*p)),anchor='mm')
        d.rounded_rectangle((x0+w1+8,y0,x0+w1+8+w2,y0+76),16,fill=(255,214,0,int(240*p)))
        d.text((x0+w1+8+w2//2,y0+39),mn,font=tf,fill=(10,10,10,int(255*p)),anchor='mm')
        if note:
            q=eo3(prog(tt,0.6,1.1)); nf=M(30,'ExtraBold'); nw=int(d.textlength(note,font=nf))+60
            d.rounded_rectangle((W//2-nw//2,y0-78,W//2+nw//2,y0-14),16,fill=(10,10,12,int(200*q)))
            d.text((W//2,y0-46),note,font=nf,fill=(255,255,255,int(255*q)),anchor='mm')
        # sağ üst küçük skor etiketi
        tg='MAÇTAN KESİTLER · FRO 5-1 LEC'; tg2=M(24,'ExtraBold'); tw=int(d.textlength(tg,font=tg2))+56
        d.rounded_rectangle((W-60-tw,130,W-60,180),12,fill=(10,10,12,170)); d.rounded_rectangle((W-60-tw+14,142,W-60-tw+20,168),3,fill=RED+(255,))
        d.text((W-60-tw+34,155),tg,font=tg2,fill=WHITE,anchor='lm')
        return finish(im,t,D)
    return D,render

# ---------------- 05b) OYUN HARİTASI ----------------
def S14():
    D=20.0; PX,PY,PW,PH=150,215,1620,630
    pit=pitchimg(PW,PH,10); av=avatar(AV['GHE'],100,(255,214,0))
    def P(x,y): return (PX+x*PW,PY+y*PH)
    STEPS=[  # zaman, renk, etiket, açıklama
     (2.0,(255,214,0),'İÇERİ KAT ETME','İçeri kat etmesi her an tehdit'),
     (6.0,(255,255,255),'SAĞIYLA ORTA','Sağ ayağıyla da etkili ortalar'),
     (10.0,(214,20,28),'BEK TAKİBİ','Bek kovalamaktan kaçınmıyor'),
     (14.0,(255,140,0),'PRES VE TOP KESME','Doğru yerde durup top kesiyor')]
    def curve(a,b,c,p,n=40):
        pts=[]
        for i in range(int(n*p)+1):
            u=i/n; pts.append(((1-u)**2*a[0]+2*(1-u)*u*b[0]+u*u*c[0],(1-u)**2*a[1]+2*(1-u)*u*b[1]+u*u*c[1]))
        return pts
    def arrowline(d,pts,col,w=8,dash=False):
        if len(pts)<2: return
        if dash:
            for i in range(0,len(pts)-1,2): d.line((pts[i],pts[i+1]),fill=col,width=w)
        else: d.line(pts,fill=col,width=w,joint='curve')
        (x1,y1),(x2,y2)=pts[-2],pts[-1]; a1=math.atan2(y2-y1,x2-x1); hl=26
        d.polygon([(x2+math.cos(a1)*hl,y2+math.sin(a1)*hl),(x2+math.cos(a1+2.4)*hl,y2+math.sin(a1+2.4)*hl),(x2+math.cos(a1-2.4)*hl,y2+math.sin(a1-2.4)*hl)],fill=col)
    def render(t,f):
        im=bg.frame(f).convert('RGB'); header(im,t,'FARÈS GHEDJEMİS','OYUN HARİTASI',90); d=ImageDraw.Draw(im,'RGBA')
        p=eo3(prog(t,0.5,1.2)); pst(im,pit,(PX,PY+int((1-p)*30)),p)
        q=eo3(prog(t,1.0,1.5))
        d.line((PX+60,PY+PH+34,PX+330,PY+PH+34),fill=(255,255,255,int(200*q)),width=5); d.polygon([(PX+330,PY+PH+20),(PX+362,PY+PH+34),(PX+330,PY+PH+48)],fill=(255,255,255,int(200*q)))
        d.text((PX+380,PY+PH+34),'HÜCUM YÖNÜ',font=M(22,'ExtraBold'),fill=(255,255,255,int(200*q)),anchor='lm')
        home=P(.60,.88)
        # 4) pres alanı (en altta çizilsin)
        q4=eo3(prog(t,14.0,14.8))
        if q4>0:
            zx,zy=P(.80,.80); rx,ry=170*q4,95*q4
            d.ellipse((zx-rx,zy-ry,zx+rx,zy+ry),fill=(255,140,0,70),outline=(255,140,0,230),width=4)
            if q4>0.9:
                for k in range(3):
                    bx,by=zx-90+k*90,zy+(-20 if k%2 else 25); d.line((bx-12,by-12,bx+12,by+12),fill=(255,255,255,230),width=5); d.line((bx-12,by+12,bx+12,by-12),fill=(255,255,255,230),width=5)
        # 1) içeri kat etme
        p1=prog(t,2.2,3.6)
        if p1>0:
            arrowline(d,curve(home,P(.70,.80),P(.80,.58),p1),(255,214,0,255))
            if t>3.6: arrowline(d,curve(P(.80,.58),P(.90,.54),P(.99,.50),prog(t,3.6,4.4)),(255,214,0,200),5,True)
        # 2) çizgiye inip orta
        p2=prog(t,6.2,7.4)
        if p2>0:
            arrowline(d,curve(home,P(.75,.93),P(.90,.92),p2),(255,255,255,255))
            if t>7.4: arrowline(d,curve(P(.90,.92),P(.97,.60),P(.92,.42),prog(t,7.4,8.3)),(255,255,255,210),5,True)
        # 3) bek takibi
        p3=prog(t,10.2,11.6)
        if p3>0: arrowline(d,curve(home,P(.48,.92),P(.30,.86),p3),(214,20,28,255),7,True)
        # oyuncu
        qa=back(prog(t,1.2,1.8))
        if qa>0.02:
            a2=av.resize((max(2,int(av.width*clamp(qa))),)*2,Image.LANCZOS); pst(im,a2,(home[0]-a2.width//2,home[1]-a2.height//2))
        # efsane kartları
        for k,(t0,col,lab,desc) in enumerate(STEPS):
            qk=eo3(prog(t,t0,t0+0.6))
            if qk<=0: continue
            act=1.0 if (k==len(STEPS)-1 or t<STEPS[k+1][0]) else 0.55
            x=PX+k*(PW//4); y=PY+PH+66; w=PW//4-16
            d.rounded_rectangle((x,y,x+w,y+92),16,fill=(14,14,16,int(220*qk)),outline=col[:3]+(int(255*qk*act),),width=3)
            d.rounded_rectangle((x+14,y+16,x+22,y+76),4,fill=col[:3]+(int(255*qk),))
            d.text((x+38,y+30),lab,font=A(32),fill=WHITE+(int(255*qk*act),),anchor='lm')
            d.text((x+38,y+66),desc,font=M(16,'Bold'),fill=GREY+(int(255*qk*act),),anchor='lm')
        return finish(im,t,D)
    return D,render

# ---------------- 09a) BONSERVİS KARTI ----------------
BON=[('2024 · ROUEN’DEN TRANSFER','300 BİN €',0.3,(160,160,168)),
     ('PİYASA DEĞERİ · TRANSFERMARKT','7,5 MİLYON €',7.5,(214,20,28)),
     ('FROSİNONE’NİN İSTEDİĞİ','15-20 MİLYON €',17.5,(255,214,0))]
BON_NOT='Reddedilen teklifler: Celtic 6 M€ · Wolves ve Norwich 9 M€'
BON_KAYNAK='Kaynak: Transferfeed ve basın haberleri, Haziran 2026 · Piyasa değeri o tarihteki değerdir'
def S15():
    D=15.0; BX0,BY0,BH=330,880,520
    def render(t,f):
        im=bg.frame(f).convert('RGB'); header(im,t,'BONSERVİS','15-20 MİLYON EDER Mİ?',90); d=ImageDraw.Draw(im,'RGBA')
        mx=20.0
        for k,(lab,val,v,col) in enumerate(BON):
            t0=1.0+k*1.6; p=eo3(prog(t,t0,t0+1.2))
            if p<=0: continue
            x=BX0+k*470; w=300; h=int(BH*v/mx*p)+8
            d.rounded_rectangle((x,BY0-h,x+w,BY0),18,fill=col+(255,))
            if k==2:
                d.rounded_rectangle((x,BY0-int(BH*15/mx*p)-8,x+w,BY0),18,fill=(255,214,0,255))
                d.rounded_rectangle((x,BY0-int(BH*20/mx*p)-8,x+w,BY0-int(BH*15/mx*p)-8),18,fill=(255,214,0,120))
            q=eo3(prog(t,t0+0.8,t0+1.3))
            top=BY0-int(BH*(20 if k==2 else v)/mx*p)-8
            d.text((x+w//2,top-50),val,font=A(66),fill=col+(int(255*q),),anchor='mm')
            d.text((x+w//2,BY0+46),lab,font=M(24,'ExtraBold'),fill=WHITE+(int(255*q),),anchor='mm')
            if k<2 and t>t0+1.4:
                qa=eo3(prog(t,t0+1.4,t0+1.8)); ax=x+w+40; ay=BY0-140
                d.line((ax,ay,ax+int(90*qa),ay),fill=(255,255,255,200),width=6)
                if qa>0.8: d.polygon([(ax+90,ay-16),(ax+118,ay),(ax+90,ay+16)],fill=(255,255,255,200))
        qn=eo3(prog(t,6.4,7.0))
        if qn>0:
            d.rounded_rectangle((960-560,960,960+560,1018),16,fill=(14,14,16,int(220*qn)),outline=(214,20,28,int(255*qn)),width=3)
            d.text((960,989),BON_NOT,font=M(28,'ExtraBold'),fill=WHITE+(int(255*qn),),anchor='mm')
            d.text((960,1046),BON_KAYNAK,font=M(18,'Bold'),fill=GREY+(int(220*qn),),anchor='mm')
        return finish(im,t,D)
    return D,render

SCENES={'01b_Kamerali_Giris':S16,'05b_Oyun_Haritasi':S14,'09a_Bonservis_Karti':S15,'07b_Lecce_Baslik':S12,'07c_Lecce_Kesitler':S13,'00_Kanca':S0,'04b_Cerny_Karsilastirma':S4b,'11_Bitis_Ekrani':S11,'01_Acilis':S1,'02_Besiktas_Sag_Kanatlari':S2,'03_Super_Lig_Siralama':S3,'04_Sezon_Karsilastirma':S4,
 '05_Profil_ve_Hucum':S5a,'06_Savunma_Pres_Fizik':S5b,'07_Zayif_Yan_Haritasi':S5c,'08_Muhtemel_11_Yedekler':S6,'09_Son_Soz':S7,'10_Siradaki_Videolar':S8}
if __name__=='__main__':
    name=sys.argv[1]; D,render=SCENES[name]()
    sc=float(os.environ.get('SCALE','1'))
    if sc!=1:
        r0=render; render=(lambda r0: (lambda t,f: r0(t/sc,int(f/sc))))(r0); D=D*sc
    if len(sys.argv)>2 and sys.argv[2]=='test':
        for tt in [float(x) for x in sys.argv[3:]] or [D*0.5,D-1]:
            render(tt,int(tt*30)).convert('RGB').save(f'{TMP}gh_{name}_{tt}.jpg')
    else:
        out=os.environ.get('OUT',O+f'GH_{name}.mp4')
        encode(f'{TMP}GH_{name}.part.mp4',int(round(D*FPS)),render); __import__('shutil').move(f'{TMP}GH_{name}.part.mp4',out)
