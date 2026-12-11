import sys as _s, os as _o; _s.path.insert(0,_o.path.join(_o.path.dirname(_o.path.abspath(__file__)),'..','..')); from config import *
import sys
from common import *
YEL=(255,214,0); RED=(214,20,28)
bg=BG(); bjk,lev=load_logos()
PX,PY,PW,PH=180,230,1560,810
P=[('NÜBEL','KALECİ',.07,.5),
 ('OUATTARA','SOL BEK',.27,.12),('EMİRHAN','STOPER',.21,.38),('AGBADOU','STOPER',.21,.62),('MURILLO','SAĞ BEK',.27,.86),
 ('SALİH ÖZCAN','ÖN LİBERO',.40,.5),
 ('ORKUN','SOL İÇ',.54,.33),('OLAITAN','SAĞ İÇ',.54,.67),
 ('TROSSARD','SOL KANAT',.69,.12),('CERNY','SAĞ KANAT',.69,.87),
 ('VLAHOVIĆ','FORVET',.85,.5)]
LINES=[[0],[1,2,3,4],[5],[6,7],[8,9],[10]]
T0={}
LS=[0.9,4.0,7.5,9.3,11.5,13.5]
for li,g in enumerate(LINES):
    for k,i in enumerate(g): T0[i]=LS[li]+k*0.12
D=16.0
import os
PHO={}
for nm,*_ in P:
    fp=f'{PHOTOS}{nm}.png'
    if os.path.exists(fp):
        im=Image.open(fp).convert('RGB').resize((200,200),Image.LANCZOS).convert('RGBA'); m=Image.new('L',(200,200),0); ImageDraw.Draw(m).ellipse((0,0,199,199),fill=255); im.putalpha(m); PHO[nm]=im
def pos(i): return (PX+P[i][2]*PW, PY+P[i][3]*PH)
def pitch():
    im=Image.new('RGBA',(PW,PH),(0,0,0,0)); d=ImageDraw.Draw(im)
    d.rounded_rectangle((0,0,PW-1,PH-1),28,fill=(14,70,34,235))
    for s in range(8):
        if s%2==0: d.rectangle((s*PW//8,0,(s+1)*PW//8,PH),fill=(18,84,41,235))
    m=Image.new('L',(PW,PH),0); ImageDraw.Draw(m).rounded_rectangle((0,0,PW-1,PH-1),28,fill=255)
    im.putalpha(ImageChops.multiply(im.split()[3],m)); d=ImageDraw.Draw(im)
    L=(255,255,255,170); w=4
    d.rounded_rectangle((8,8,PW-9,PH-9),22,outline=L,width=w)
    d.line((PW//2,8,PW//2,PH-9),fill=L,width=w); d.ellipse((PW//2-90,PH//2-90,PW//2+90,PH//2+90),outline=L,width=w)
    for sx in (0,1):
        x0=8 if sx==0 else PW-9
        sg=1 if sx==0 else -1
        d.rectangle(tuple(sorted((x0,PH//2-190)))+(x0+sg*260,PH//2+190) if sg>0 else (x0-260,PH//2-190,x0,PH//2+190),outline=L,width=w)
        d.rectangle((x0,PH//2-90,x0+sg*90,PH//2+90) if sg>0 else (x0-90,PH//2-90,x0,PH//2+90),outline=L,width=w)
    return im
pit=pitch()
def render(t,f):
    im=bg.frame(f); d=ImageDraw.Draw(im)
    # title
    pa=eo3(prog(t,0.1,0.6)); tf=M(30,'ExtraBold'); tag='LEVERKUSEN – BEŞİKTAŞ'; w=int(d.textlength(tag,font=tf))+50
    d.rectangle((90,36,90+int(w*pa),36+52),fill=YEL)
    if pa>.95: d.text((115,36+9),tag,font=tf,fill=(10,10,10))
    pt=eo3(prog(t,0.3,0.9)); lay=Image.new('RGBA',(900,130),(0,0,0,0)); ImageDraw.Draw(lay).text((0,0),'MUHTEMEL 11',font=A(96),fill=(255,255,255,int(255*pt)))
    im.alpha_composite(lay,(90,86+int(20*(1-pt))))
    # formation chip
    pc=back(prog(t,0.6,1.2))
    if pc>0.01:
        cw=int(300*clamp(pc)); d.rounded_rectangle((W-90-cw,50,W-90,140),18,fill=RED)
        if pc>.9: d.text((W-90-150,95),'4-1-4-1',font=A(64),fill=(255,255,255),anchor='mm')
    pp=eo3(prog(t,0.3,1.2)); paste_a(im,pit,(PX,PY+int(30*(1-pp))),pp)
    # connectors
    lay=Image.new('RGBA',(W,H),(0,0,0,0)); ld=ImageDraw.Draw(lay)
    con=[(0,2),(0,3),(2,1),(3,4),(2,5),(3,5),(5,6),(5,7),(6,8),(7,9),(6,10),(7,10),(1,2),(3,2),(3,4),(6,7),(8,10),(9,10)]
    cs=[(0,1),(0,4),(1,2),(2,3),(3,4),(2,5),(3,5),(5,6),(5,7),(6,7),(6,8),(7,9),(8,10),(9,10),(6,10),(7,10)]
    for a,b in cs:
        s=max(T0[a],T0[b])+0.35; p=eo3(prog(t,s,s+0.6))
        if p>0:
            x1,y1=pos(a); x2,y2=pos(b); ld.line((x1,y1,x1+(x2-x1)*p,y1+(y2-y1)*p),fill=(255,255,255,110),width=3)
    im.alpha_composite(lay)
    # players
    nf=A(30); rf=M(17,'ExtraBold')
    for i,(nm,role,_,_) in enumerate(P):
        p=prog(t,T0[i],T0[i]+0.6)
        if p<=0: continue
        s=max(0.01,back(p)); x,y=pos(i); r=int(40*s)
        # shadow + glow
        gl=Image.new('RGBA',(300,300),(0,0,0,0)); ImageDraw.Draw(gl).ellipse((150-r-12,150-r-12,150+r+12,150+r+12),fill=(214,20,28,int(90*clamp(p))))
        gl=gl.filter(ImageFilter.GaussianBlur(14)); im.alpha_composite(gl,(int(x)-150,int(y)-150))
        d=ImageDraw.Draw(im)
        if nm in PHO:
            r=int(52*s); ph=PHO[nm].resize((2*r,2*r),Image.LANCZOS); d.ellipse((x-r-5,y-r-5,x+r+5,y+r+5),fill=(255,255,255)); im.alpha_composite(ph,(int(x)-r,int(y)-r)); d=ImageDraw.Draw(im)
        else:
            d.ellipse((x-r,y-r,x+r,y+r),fill=RED,outline=(255,255,255),width=5)
            d.text((x,y+2),nm[0],font=A(int(46*s)+1),fill=(255,255,255),anchor='mm')
        if p>0.5:
            q=clamp((p-0.5)*2)
            tw_=int(d.textlength(nm,font=nf))+28
            pl=Image.new('RGBA',(tw_,44),(0,0,0,0)); pd=ImageDraw.Draw(pl)
            pd.rounded_rectangle((0,0,tw_-1,43),10,fill=(10,10,10,225)); pd.text((tw_//2,23),nm,font=nf,fill=(255,255,255),anchor='mm')
            a=pl.split()[3].point(lambda v:int(v*q)); pl.putalpha(a); im.alpha_composite(pl,(int(x-tw_/2),int(y+r+8)))
            rw=int(d.textlength(role,font=rf))+20
            rl=Image.new('RGBA',(rw,26),(0,0,0,0)); rd=ImageDraw.Draw(rl); rd.rectangle((0,0,rw,25),fill=YEL+(255,)); rd.text((rw//2,13),role,font=rf,fill=(10,10,10),anchor='mm')
            a=rl.split()[3].point(lambda v:int(v*q)); rl.putalpha(a); im.alpha_composite(rl,(int(x-rw/2),int(y+r+56)))
    # attack arrow hint + logos
    lg=eo3(prog(t,0.4,1.0)); paste_a(im,fit(bjk,70),(PX+14,PY-80),0)  # placeholder (no-op)
    # Vlahovic highlight pulse after all in
    pv=prog(t,14.0,14.8)
    if pv>0:
        x,y=pos(10); k=(t-14.0)%1.4/1.4
        rr=int(60+60*k); a=int(200*(1-k)*clamp(pv)); d=ImageDraw.Draw(im); d.ellipse((x-rr,y-rr,x+rr,y+rr),outline=YEL+(a,),width=5)
    # source line
    d=ImageDraw.Draw(im); d.text((W-90,H-40),'Tahmini diziliş',font=M(20,'Bold'),fill=(255,255,255,170),anchor='rm')
    k=min(prog(t,0,0.3),1-prog(t,D-0.4,D))
    return Image.blend(Image.new('RGBA',(W,H),(0,0,0,255)),im,k)
if __name__=='__main__':
    if len(sys.argv)>1 and sys.argv[1]=='test':
        for tt in (5.0,10.5,15.0):
            render(tt,int(tt*30)).convert('RGB').save(f'{TMP}xi_{tt}.jpg')
    else:
        encode(CIKTI+'Muhtemel_11_Fotolu_16sn.mp4',int(D*FPS),render)
