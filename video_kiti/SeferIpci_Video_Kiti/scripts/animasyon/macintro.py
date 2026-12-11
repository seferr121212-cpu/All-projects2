import sys as _s, os as _o; _s.path.insert(0,_o.path.join(_o.path.dirname(_o.path.abspath(__file__)),'..','..')); from config import *
import sys
from common import *
bjk,lev=load_logos(); bg=BG(); U=GIRDILER
RED=(227,34,33); WHITE=(245,245,245); YEL=(255,214,0)
def black_to_alpha(img):
    a=np.array(img.convert('RGB')).astype(np.float32); al=np.clip(a.max(axis=2)*3.2,0,255)
    return Image.fromarray(np.dstack([a.astype(np.uint8),al.astype(np.uint8)]))
ELL=fit(black_to_alpha(Image.open(U+'7c8e5be1-image.png')),150)
_c=Image.open(U+'33741a9c-image.jpg').convert('RGB'); _m=np.array(_c).min(axis=2)<225
_ys,_xs=np.where(_m); _c=_c.crop((_xs.min(),_ys.min(),_xs.max()+1,_ys.max()+1)); _s=max(_c.size); _c=_c.resize((int(_c.width*1.0),int(_c.height*1.0)))
CEL=circle_crop(_c.resize((_c.width*3,_c.height*3),Image.LANCZOS),inset=6)
DIN=white_to_alpha(Image.open(U+'5ec71078-image.png').convert('RGB'),tol=10)
LH=330
MATCH={'celje':dict(home=fit(lev,LH),away=fit(CEL,LH),hn='LEVERKUSEN',an='CELJE',out=CIKTI+'Giris_Leverkusen_Celje.mp4'),
       'dinamo':dict(home=fit(DIN,LH),away=fit(lev,LH),hn='DİNAMO ZAGREB',an='LEVERKUSEN',out=CIKTI+'Giris_Dinamo_Leverkusen.mp4')}
D=4.2
def tw(d,t,f): return d.textlength(t,font=f)
def make(k):
    m=MATCH[k]
    def render(t,f):
        im=bg.frame(f); d=ImageDraw.Draw(im)
        pe=eo3(prog(t,0.1,0.7)); paste_a(im,ELL,(W-90-ELL.width,40-int((1-pe)*30)),pe)
        # tag
        ta=eo3(prog(t,0.2,0.7)); tf=M(34,'ExtraBold'); tag='AVRUPA LİGİ'; w=int(tw(d,tag,tf))+60
        d.rectangle((W//2-w//2,110,W//2-w//2+int(w*ta),110+64),fill=YEL)
        if ta>.95: d.text((W//2,143),tag,font=tf,fill=(10,10,10),anchor='mm')
        # title
        tt=eo3(prog(t,0.4,1.0)); lay=Image.new('RGBA',(W,170),(0,0,0,0)); ImageDraw.Draw(lay).text((W//2,85),'MAÇTAN KESİTLER',font=A(120),fill=(255,255,255,int(255*tt)),anchor='mm'); im.alpha_composite(lay,(0,200+int((1-tt)*30)))
        # logos from sides
        ph=eio(prog(t,0.7,1.5)); pa=eio(prog(t,0.85,1.65))
        hx=lerp(-400,W//2-430,ph); ax=lerp(W+400,W//2+430,pa)
        h=m['home']; a=m['away']; cy=640
        for img,x,p in ((h,hx,ph),(a,ax,pa)):
            sh=Image.new('RGBA',(img.width+120,img.height+120),(0,0,0,0)); sh.paste((0,0,0,120),(60,70),img.split()[3]); sh=sh.filter(ImageFilter.GaussianBlur(20))
            paste_a(im,sh,(x-sh.width//2,cy-sh.height//2),clamp(p*1.5)); 
            bounce=1+0.04*math.sin((t-0.9)*9)*max(0,1-(t-0.9)/1.2) if t>0.9 else 1
            im2=img if bounce==1 else img.resize((int(img.width*bounce),int(img.height*bounce)),Image.LANCZOS)
            paste_a(im,im2,(x-im2.width//2,cy-im2.height//2),clamp(p*1.5))
        pv=back(prog(t,1.5,2.0))
        if pv>0.02: d.text((W//2,cy),'VS',font=A(int(120*min(max(pv,0),1.3))+1),fill=(255,255,255),anchor='mm')
        # names
        for txt,cx,t0 in ((m['hn'],W//2-430,1.7),(m['an'],W//2+430,1.85)):
            q=eo3(prog(t,t0,t0+0.5)); lay=Image.new('RGBA',(800,120),(0,0,0,0)); ImageDraw.Draw(lay).text((400,60),txt,font=A(62),fill=(255,255,255,int(255*q)),anchor='mm'); im.alpha_composite(lay,(cx-400,880+int((1-q)*20)-60+30))
        ImageDraw.Draw(im).text((W-60,H-40),'SEFER İPÇİ',font=A(26),fill=(255,255,255,70),anchor='rm')
        # slash wipe out
        sp=prog(t,3.4,4.0)
        if 0<sp<1:
            xx=lerp(-500,W+500,eio(sp)); lay=Image.new('RGBA',(W,H),(0,0,0,0)); ld=ImageDraw.Draw(lay)
            ld.polygon([(xx-260,H),(xx,0),(xx+230,0),(xx-30,H)],fill=RED+(255,)); ld.polygon([(xx-300,H),(xx-40,0),(xx-10,0),(xx-270,H)],fill=(255,255,255,255)); im.alpha_composite(lay)
        k_=min(prog(t,0,0.25),1-prog(t,D-0.3,D)); return Image.blend(Image.new('RGBA',(W,H),(0,0,0,255)),im,k_)
    return render
if __name__=='__main__':
    for k in (sys.argv[2:] if sys.argv[1]=='go' else MATCH):
        r=make(k)
        if sys.argv[1]=='test': 
            for tt in (2.6,3.7): r(tt,int(tt*30)).convert('RGB').save(f'{TMP}mi_{k}_{tt}.jpg',quality=88)
        else: encode(MATCH[k]['out'],int(D*FPS),r)
