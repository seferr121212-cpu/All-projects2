import sys as _s, os as _o; _s.path.insert(0,_o.path.join(_o.path.dirname(_o.path.abspath(__file__)),'..','..')); from config import *
import sys
from common import *
bg=BG(); bjk,lev=load_logos()
RED=(227,34,33); WHITE=(245,245,245); YEL=(255,214,0); GREY=(170,170,176)
PX,PY,PW,PH=180,215,1560,700
def pitch():
    im=Image.new('RGBA',(PW,PH),(0,0,0,0)); d=ImageDraw.Draw(im)
    d.rounded_rectangle((0,0,PW-1,PH-1),28,fill=(14,70,34,235))
    for s in range(8):
        if s%2==0: d.rectangle((s*PW//8,0,(s+1)*PW//8,PH),fill=(18,84,41,235))
    m=Image.new('L',(PW,PH),0); ImageDraw.Draw(m).rounded_rectangle((0,0,PW-1,PH-1),28,fill=255)
    im.putalpha(ImageChops.multiply(im.split()[3],m)); d=ImageDraw.Draw(im)
    L=(255,255,255,170); w=4
    d.rounded_rectangle((8,8,PW-9,PH-9),22,outline=L,width=w); d.line((PW//2,8,PW//2,PH-9),fill=L,width=w); d.ellipse((PW//2-80,PH//2-80,PW//2+80,PH//2+80),outline=L,width=w)
    bh=170
    d.rectangle((8,PH//2-bh,8+250,PH//2+bh),outline=L,width=w); d.rectangle((8,PH//2-80,8+85,PH//2+80),outline=L,width=w)
    d.rectangle((PW-9-250,PH//2-bh,PW-9,PH//2+bh),outline=L,width=w); d.rectangle((PW-9-85,PH//2-80,PW-9,PH//2+80),outline=L,width=w)
    return im
PIT=pitch()
def P(x,y): return (PX+x*PW,PY+y*PH)
def tw(d,t,f): return d.textlength(t,font=f)
def pos_at(keys,t):
    if t<=keys[0][0]: return keys[0][1],keys[0][2]
    for (t0,x0,y0),(t1,x1,y1) in zip(keys,keys[1:]):
        if t<=t1:
            p=eio(clamp((t-t0)/(t1-t0))); return lerp(x0,x1,p),lerp(y0,y1,p)
    return keys[-1][1],keys[-1][2]
def bez(a,b,c,n=60):
    pts=[]
    for i in range(n+1):
        s=i/n; pts.append(((1-s)**2*a[0]+2*(1-s)*s*c[0]+s*s*b[0],(1-s)**2*a[1]+2*(1-s)*s*c[1]+s*s*b[1]))
    return pts
def draw_path(d,pts,p,col,wd=8,dash=False):
    n=max(2,int(len(pts)*p)); seg=pts[:n]
    for i in range(len(seg)-1):
        if dash and (i//3)%2==1: continue
        d.line([seg[i],seg[i+1]],fill=col,width=wd)
    if p>=0.98 and len(seg)>2:
        (x1,y1),(x2,y2)=seg[-4],seg[-1]; a=math.atan2(y2-y1,x2-x1); L=30
        d.polygon([(x2,y2),(x2-L*math.cos(a-0.45),y2-L*math.sin(a-0.45)),(x2-L*math.cos(a+0.45),y2-L*math.sin(a+0.45))],fill=col)
def run(sc,out,test=None):
    D=sc['D']; pl=sc['players']
    def render(t,f):
        im=bg.frame(f); d=ImageDraw.Draw(im)
        pa=eo3(prog(t,0.1,0.6)); tf=M(30,'ExtraBold'); tag=sc['tag']; w=int(tw(d,tag,tf))+50
        d.rectangle((90,36,90+int(w*pa),36+52),fill=YEL)
        if pa>.95: d.text((115,36+9),tag,font=tf,fill=(10,10,10))
        pt=eo3(prog(t,0.3,0.9)); lay=Image.new('RGBA',(1500,120),(0,0,0,0)); ImageDraw.Draw(lay).text((0,0),sc['title'],font=A(88),fill=(255,255,255,int(255*pt)))
        im.alpha_composite(lay,(90,92+int(20*(1-pt))))
        # legend
        lg=eo3(prog(t,0.6,1.1)); d=ImageDraw.Draw(im); y=60
        items=[]
        if sc.get('bjk'): items.append((WHITE,(0,0,0),'BEŞİKTAŞ'))
        items.append((RED,(255,255,255),'LEVERKUSEN'))
        x=W-90
        for fill,ol,nm in reversed(items):
            ft=M(24,'ExtraBold'); tww=int(tw(d,nm,ft)); x-=tww; d.text((x,y),nm,font=ft,fill=(235,235,238,int(255*lg)),anchor='lm'); x-=34; d.ellipse((x-14,y-14,x+14,y+14),fill=fill+(int(255*lg),),outline=ol+(255,),width=3); x-=44
        pp=eo3(prog(t,0.3,1.0)); paste_a(im,PIT,(PX,PY+int(30*(1-pp))),pp)
        lay=Image.new('RGBA',(W,H),(0,0,0,0)); ld=ImageDraw.Draw(lay)
        # zones
        for z in sc.get('zones',[]):
            a=eo3(prog(t,z['t0'],z['t0']+0.5))*(1-eo3(prog(t,z['t1']-0.4,z['t1'])))
            if a<=0.01: continue
            x0,y0=P(z['x0'],z['y0']); x1,y1=P(z['x1'],z['y1']); pu=0.5+0.5*math.sin(t*5)
            col=z.get('col',YEL)
            zl=Image.new('RGBA',(W,H),(0,0,0,0)); zd=ImageDraw.Draw(zl)
            zd.ellipse((x0,y0,x1,y1),fill=col+(int(70*a),),outline=col+(int((160+80*pu)*a),),width=6)
            lay.alpha_composite(zl)
            if z.get('text'):
                ft=A(34); tt=z['text']; ww=int(tw(ld,tt,ft))+30; cx=(x0+x1)/2; cy=(y0+y1)/2 if z.get('inside') else (y0-34 if z.get('above',True) else y1+34)
                if 'lx' in z: cx,cy=P(z['lx'],z['ly'])
                ld.rounded_rectangle((cx-ww/2,cy-24,cx+ww/2,cy+24),10,fill=col+(int(255*a),)); ld.text((cx,cy+1),tt,font=ft,fill=(10,10,10,int(255*a)),anchor='mm')
        # arrows
        for ar in sc.get('arrows',[]):
            p=eo3(prog(t,ar['t0'],ar['t1'])); fade=1-eo3(prog(t,ar['t1']+ar.get('hold',2.5),ar['t1']+ar.get('hold',2.5)+0.5))
            if p<=0 or fade<=0.01: continue
            pts=[P(*q) for q in (bez(ar['a'],ar['b'],ar['c']) if 'c' in ar else [ar['a'],ar['b']])] if 'c' in ar else None
            if pts is None:
                a=P(*ar['a']); b=P(*ar['b']); pts=[(a[0]+(b[0]-a[0])*i/40,a[1]+(b[1]-a[1])*i/40) for i in range(41)]
            al=Image.new('RGBA',(W,H),(0,0,0,0)); ad=ImageDraw.Draw(al); draw_path(ad,pts,p,ar.get('col',YEL),8,ar.get('dash',False))
            if fade<1: al.putalpha(al.split()[3].point(lambda v:int(v*fade)))
            lay.alpha_composite(al)
        for lk in sc.get('links',[]):
            a=eo3(prog(t,lk['t0'],lk['t0']+0.6))
            if a<=0.01: continue
            for i1,i2 in lk['pairs']:
                x1,y1=P(*pos_at(pl[i1]['keys'],t)); x2,y2=P(*pos_at(pl[i2]['keys'],t))
                ld.line([(x1,y1),(x2,y2)],fill=(255,214,0,int(235*a)),width=7)
        im.alpha_composite(lay); d=ImageDraw.Draw(im)
        # players
        for pid,p in pl.items():
            sp=prog(t,p.get('show',0.8),p.get('show',0.8)+0.5)
            if sp<=0: continue
            x,y=pos_at(p['keys'],t); X,Y=P(x,y); s=max(0.01,back(sp)); r=int(31*s)
            team=p['team']; fill=WHITE if team=='B' else RED; ol=(0,0,0) if team=='B' else (255,255,255)
            if p.get('ball'): pass
            pn=p.get('photo') or p.get('label')
            if team=='B' and pn in PHO:
                r=int(40*s); ph=PHO[pn].resize((2*r,2*r),Image.LANCZOS)
                d.ellipse((X-r-4,Y-r-4,X+r+4,Y+r+4),fill=(255,255,255),outline=(0,0,0),width=2); im.alpha_composite(ph,(int(X)-r,int(Y)-r)); d=ImageDraw.Draw(im)
            elif team=='L' and LP.get(pid) in PHO:
                r=int(40*s); ph=PHO[LP[pid]].resize((2*r,2*r),Image.LANCZOS)
                d.ellipse((X-r-5,Y-r-5,X+r+5,Y+r+5),fill=RED,outline=(255,255,255),width=3); im.alpha_composite(ph,(int(X)-r,int(Y)-r)); d=ImageDraw.Draw(im)
            else:
                d.ellipse((X-r,Y-r,X+r,Y+r),fill=fill,outline=ol,width=4)
            for rg in sc.get('rings',[]):
                if rg['id']==pid and rg['t0']<=t<=rg['t1']:
                    k=(t-rg['t0'])%1.2/1.2; rr=int(46+26*k); a=int(230*(1-k)*min(1,(t-rg['t0'])*3,(rg['t1']-t)*3))
                    d.ellipse((X-46,Y-46,X+46,Y+46),outline=YEL+(255,),width=5); d.ellipse((X-rr,Y-rr,X+rr,Y+rr),outline=YEL+(a,),width=4)
            if p.get('label') and sp>0.6:
                ft=A(24); nm=p['label']; ww=int(tw(d,nm,ft))+20
                oy=(-r-38) if p.get('lp')=='up' else (r+6)
                d.rounded_rectangle((X-ww/2,Y+oy,X+ww/2,Y+oy+32),8,fill=(10,10,10,235)); d.text((X,Y+oy+17),nm,font=ft,fill=(255,255,255),anchor='mm')
            if p.get('ball') and sp>0.6:
                bx=X+r+4; by=Y-r+4; d.ellipse((bx-9,by-9,bx+9,by+9),fill=(255,255,255),outline=(0,0,0),width=2)
        # captions
        for c in sc['caps']:
            a=eo3(prog(t,c['t0'],c['t0']+0.45))*(1-eo3(prog(t,c['t1']-0.35,c['t1'])))
            if a<=0.01: continue
            lay=Image.new('RGBA',(W,130),(0,0,0,0)); ld=ImageDraw.Draw(lay)
            x=90
            if c.get('tag'):
                ft=A(40); ww=int(tw(ld,c['tag'],ft))+36; ld.rounded_rectangle((x,22,x+ww,86),10,fill=YEL+(255,)); ld.text((x+ww/2,55),c['tag'],font=ft,fill=(10,10,10),anchor='mm'); x+=ww+24
            ld.text((x,55),c['text'],font=A(c.get('sz',50)),fill=(255,255,255,255),anchor='lm')
            lay.putalpha(lay.split()[3].point(lambda v:int(v*a))); im.alpha_composite(lay,(0,930+int((1-a)*20)))
        d=ImageDraw.Draw(im); d.text((W-60,H-30),'SEFER İPÇİ',font=A(24),fill=(255,255,255,70),anchor='rm')
        k=min(prog(t,0,0.3),1-prog(t,D-0.4,D)); return Image.blend(Image.new('RGBA',(W,H),(0,0,0,255)),im,k)
    if test:
        for tt in test: render(tt,int(tt*30)).convert('RGB').save(f'{TMP}tac_{os.path.basename(out)[:-4]}_{tt}.jpg',quality=88)
    else: encode(out,int(D*FPS),render)
import os
import os
PHO={}
LP={'quansah':'QUANSAH','bade':'BADÉ','medina':'MEDINA','vasquez':'VÁSQUEZ','vas':'VÁSQUEZ'}
for _n in ['TROSSARD','OUATTARA','VLAHOVIĆ','OLAITAN','NÜBEL','EMİRHAN','AGBADOU','MURILLO','SALİH ÖZCAN','ORKUN','CERNY','TAPSOBA','MEDINA','BADÉ','VÁSQUEZ','QUANSAH']:
    _fp=f'{PHOTOS}{_n}.png'
    if os.path.exists(_fp):
        _im=Image.open(_fp).convert('RGB').resize((240,240),Image.LANCZOS).convert('RGBA'); _m=Image.new('L',(240,240),0); ImageDraw.Draw(_m).ellipse((0,0,239,239),fill=255); _im.putalpha(_m); PHO[_n]=_im
def L(label=None,keys=None,show=0.8,**k): return dict(team='L',label=label,keys=keys,show=show,**k)
def B(label=None,keys=None,show=0.8,**k): return dict(team='B',label=label,keys=keys,show=show,**k)
def S(x,y): return [(0,x,y)]
OUTD=CIKTI
# ---------- A: dizilis
def scene_A():
    f4={'gk':(.94,.5),'quansah':(.76,.14),'bade':(.80,.38),'medina':(.80,.62),'gutierrez':(.76,.86),'dm1':(.62,.40),'dm2':(.62,.60),'vasquez':(.44,.14),'cam':(.44,.5),'lw':(.44,.86),'st':(.30,.5)}
    f3={'gk':(.94,.5),'quansah':(.78,.28),'bade':(.82,.5),'medina':(.78,.72),'gutierrez':(.36,.93),'dm1':(.62,.42),'dm2':(.62,.58),'vasquez':(.36,.07),'cam':(.38,.30),'lw':(.38,.70),'st':(.30,.5)}
    f5={'gk':(.94,.5),'quansah':(.80,.28),'bade':(.82,.5),'medina':(.80,.72),'gutierrez':(.76,.92),'dm1':(.62,.40),'dm2':(.62,.60),'vasquez':(.76,.08),'cam':(.60,.20),'lw':(.60,.80),'st':(.48,.5)}
    labels={'quansah':'QUANSAH','bade':'BADÉ','gutierrez':'GUTIERREZ','vasquez':'VASQUEZ'}
    pl={}
    for i,k in enumerate(f4):
        pl[k]=L(labels.get(k),[(0,)+f4[k],(5.0,)+f4[k],(6.6,)+f3[k],(10.2,)+f3[k],(11.8,)+f5[k]],show=0.7+0.06*i)
    return dict(D=15.0,tag='TAKTİK NOTU 01',title='LEVERKUSEN DİZİLİŞİ',players=pl,
      caps=[dict(t0=1.2,t1=4.9,tag='4-2-3-1',text='TOPA SAHİPKEN'),dict(t0=6.8,t1=10.0,tag='3-2-5',text='QUANSAH İÇERİ GİRER · GUTIERREZ + VASQUEZ GENİŞLİKTE'),dict(t0=12.0,t1=14.6,tag='5-4-1',text='TOP RAKİPTEYKEN')],
      rings=[dict(id='quansah',t0=5.0,t1=7.5),dict(id='gutierrez',t0=7.4,t1=10.0),dict(id='vasquez',t0=7.4,t1=10.0)])
def scene_B():
    f4={'gk':(.94,.5),'quansah':(.76,.14),'bade':(.80,.38),'medina':(.80,.62),'gutierrez':(.76,.86),'dm1':(.62,.40),'dm2':(.62,.60),'vasquez':(.44,.14),'cam':(.44,.5),'lw':(.44,.86),'st':(.30,.5)}
    pl={}
    for i,k in enumerate(f4): 
        keys=[(0,)+f4[k]]
        if k=='quansah': keys=[(0,.76,.14),(3.4,.76,.14),(4.4,.78,.28),(6.0,.78,.28),(6.8,.58,.12),(8.8,.26,.20),(9.6,.62,.20),(11.4,.62,.20),(12.2,.56,.46)]
        pl[k]=L({'quansah':'QUANSAH','bade':'BADÉ'}.get(k),keys,show=0.7+0.06*i,lp='up' if k=='quansah' else None)
    return dict(D=17.0,tag='TAKTİK NOTU 02',title='QUANSAH: STOPER DEĞİL, KANAT BEK',players=pl,
      caps=[dict(t0=1.0,t1=3.3,tag='ROL',text='SAĞ BEK GİBİ BAŞLAR'),dict(t0=4.5,t1=6.6,tag='3\'LÜ',text='2 STOPERİN YANINA YERLEŞİR'),dict(t0=7.0,t1=9.6,tag='KOŞU',text='DELİCİ KOŞULAR · SAVUNMA DENGESİNİ BOZAR'),dict(t0=10.0,t1=13.0,tag='ORTA SAHA',text='ÇOĞUNLUK SAĞLAR · EŞLEŞME ZORLAŞIR'),dict(t0=13.6,t1=16.6,tag='SONUÇ',text='SAVUNMASI ZOR · BOZMASI KOLAY')],
      arrows=[dict(a=(.78,.28),b=(.26,.20),c=(.52,.04),t0=6.8,t1=8.8,hold=1.8,dash=False)],
      zones=[dict(x0=.46,y0=.30,x1=.70,y1=.70,t0=11.2,t1=13.4,text='ORTA SAHA',above=True)],
      rings=[dict(id='quansah',t0=0.9,t1=13.0)])
def scene_C():
    pl={}
    pl['trossard']=B('TROSSARD',[(0,.68,.08),(2.8,.68,.08),(4.4,.77,.34)],show=0.7)
    pl['ouattara']=B('OUATTARA',[(0,.46,.30),(6.4,.46,.30),(8.2,.80,.10)],show=0.76)
    pl['mid']=B(None,[(0,.54,.46)],show=0.82,ball=True)
    for i,(k,x,y) in enumerate([('b1',.50,.68),('b2',.34,.5),('b3',.64,.60)]): pl[k]=B(None,S(x,y),show=0.88+0.05*i)
    pl['gk']=L(None,S(.95,.5),show=0.9)
    pl['quansah']=L('QUANSAH',[(0,.86,.15),(4.2,.86,.15),(5.6,.84,.27)],show=0.95)
    pl['bade']=L('BADÉ',S(.88,.45),show=1.0); pl['medina']=L(None,S(.88,.64),show=1.05); pl['gut']=L(None,S(.86,.83),show=1.1)
    for i,(k,x,y) in enumerate([('m2',.72,.48),('m3',.72,.66),('m4',.72,.84)]): pl[k]=L(None,S(x,y),show=1.15+0.05*i)
    return dict(D=14.0,tag='TAKTİK NOTU 03',title='TROSSARD: QUANSAH – BADÉ ARASI',bjk=True,players=pl,
      caps=[dict(t0=1.3,t1=4.2,tag='1',text='TROSSARD İÇERİ GİRER · QUANSAH–BADÉ ARASINA'),dict(t0=4.6,t1=7.0,tag='2',text='QUANSAH İÇERİ ÇEKİLİR · KANATTA BOŞLUK'),dict(t0=7.2,t1=13.4,tag='3',text='OUATTARA ASİST ZONE\'DA TOPLA RAHAT BULUŞUR')],
      arrows=[dict(a=(.68,.08),b=(.77,.34),t0=2.8,t1=4.2,hold=4),dict(a=(.46,.30),b=(.80,.10),t0=6.4,t1=8.2,hold=3),dict(a=(.54,.46),b=(.78,.115),t0=8.2,t1=9.4,col=WHITE,hold=3)],
      zones=[dict(x0=.70,y0=.02,x1=.95,y1=.19,t0=5.8,t1=13.2,text='ASİST ZONE',lx=.58,ly=.07)],
      rings=[dict(id='trossard',t0=1.2,t1=4.4),dict(id='ouattara',t0=7.0,t1=10)])
def scene_D():
    pl={}
    pl['vlahovic']=B('VLAHOVIĆ',[(0,.70,.50),(2.6,.70,.50),(4.4,.62,.78)],show=0.7)
    pl['olaitan']=B('OLAITAN',[(0,.52,.62),(5.0,.52,.62),(6.8,.80,.50)],show=0.76,lp='up')
    pl['mid']=B(None,[(0,.46,.40)],show=0.82,ball=True)
    for i,(k,x,y) in enumerate([('b1',.60,.24),('b2',.34,.55)]): pl[k]=B(None,S(x,y),show=0.88+0.05*i)
    pl['gk']=L(None,S(.95,.5),show=0.9); pl['quansah']=L(None,S(.85,.22),show=0.95); pl['bade']=L(None,S(.87,.40),show=1.0)
    pl['medina']=L(None,[(0,.87,.60),(3.2,.87,.60),(5.0,.82,.72)],show=1.05); pl['gut']=L(None,S(.85,.82),show=1.1)
    for i,(k,x,y) in enumerate([('m2',.72,.42),('m3',.72,.60)]): pl[k]=L(None,S(x,y),show=1.15+0.05*i)
    return dict(D=14.0,tag='TAKTİK NOTU 04',title='OLAITAN: BOŞALAN ALANA KOŞU',bjk=True,players=pl,
      caps=[dict(t0=1.3,t1=4.4,tag='1',text='VLAHOVIĆ KANADA KAYAR · STOPERİ YANINA ÇEKER'),dict(t0=4.8,t1=8.0,tag='2',text='OLAITAN BOŞALAN ALANA KOŞU ATAR'),dict(t0=8.2,t1=13.4,tag='SONUÇ',text='LEVERKUSEN ADAM PAYLAŞIMI BOZULUR')],
      arrows=[dict(a=(.70,.50),b=(.62,.78),t0=2.6,t1=4.4,hold=5),dict(a=(.52,.62),b=(.80,.50),t0=5.0,t1=6.8,hold=4)],
      zones=[dict(x0=.72,y0=.36,x1=.90,y1=.62,t0=4.6,t1=13.2,text='BOŞALAN ALAN',lx=.74,ly=.27)],
      rings=[dict(id='vlahovic',t0=1.2,t1=4.6),dict(id='olaitan',t0=5.0,t1=8.2)])
def scene_E():
    bj={'agb':(.18,.40),'emi':(.18,.60),'mur':(.24,.88),'oua':(.24,.12),'sal':(.34,.50),'ork':(.44,.36),'ola':(.44,.66),'cer':(.56,.86),'tro':(.56,.12)}
    pl={}
    pl['nubel']=B('NÜBEL',S(.05,.5),show=0.7,ball=True)
    PN={'agb':'AGBADOU','emi':'EMİRHAN','mur':'MURILLO','oua':'OUATTARA','sal':'SALİH ÖZCAN','ork':'ORKUN','ola':'OLAITAN','cer':'CERNY','tro':'TROSSARD'}
    for i,(k,(x,y)) in enumerate(bj.items()): pl[k]=B(None,S(x,y),show=0.76+0.05*i,photo=PN[k])
    pl['vlahovic']=B('VLAHOVIĆ',[(0,.68,.50),(3.6,.68,.50),(5.4,.56,.27)],show=1.25)
    off=.045
    mk={'st':'agb','cam':'emi','wr':'oua','wl':'mur','d1':'sal','d2':'ork','medina':'ola','gut':'cer','quansah':'tro'}
    lab={'wr':'VASQUEZ','quansah':'QUANSAH'}
    for i,(k,m) in enumerate(mk.items()):
        x,y=bj[m]; pl[k]=L(lab.get(k),S(x+off,y+(0.0)),show=0.9+0.05*i,lp='up' if k=='quansah' else None)
    pl['bade']=L('BADÉ',[(0,.68+off,.50),(3.8,.68+off,.50),(5.6,.56+off,.30)],show=1.4,lp='up')
    pl['gk']=L(None,S(.90,.5),show=1.45)
    pairs=[(k,m) for k,m in mk.items()]+[('bade','vlahovic')]
    return dict(D=16.0,tag='TAKTİK NOTU 05',title='ÇIKIŞ: ADAM ADAMA PRES, UZUN TOP',bjk=True,players=pl,
      links=[dict(t0=1.8,pairs=pairs)],
      caps=[dict(t0=1.8,t1=4.8,tag='PRES',text='ADAM ADAMA YÜKSEK PRES · YAKIN TAKİP'),dict(t0=5.0,t1=8.2,tag='ÇÖZÜM',text='VLAHOVIĆ KANADA YAKLAŞIR · MARKÖRÜ PEŞİNDE'),dict(t0=8.4,t1=15.4,tag='HAVA TOPU',text='NÜBEL UZUN OYNAR · VASQUEZ–QUANSAH KANADI')],
      arrows=[dict(a=(.05,.5),b=(.56,.20),c=(.28,.0),t0=8.0,t1=10.2,hold=4,col=YEL)],
      zones=[dict(x0=.46,y0=.04,x1=.70,y1=.38,t0=8.6,t1=15.6,text='HAVA TOPU',lx=.58,ly=.47)],
      rings=[dict(id='vlahovic',t0=5.0,t1=8.4),dict(id='nubel',t0=7.6,t1=10.5)])
SC={'A':(scene_A,'Taktik_01_Leverkusen_Dizilisi.mp4'),'B':(scene_B,'Taktik_02_Quansah_Rolu.mp4'),'C':(scene_C,'Taktik_03_Trossard_Bosluk.mp4'),'D':(scene_D,'Taktik_04_Olaitan_Kosu.mp4'),'E':(scene_E,'Taktik_05_Uzun_Top_Cikis.mp4')}
if __name__=='__main__':
    mode=sys.argv[1]
    for k in sys.argv[2:] or SC:
        fn,out=SC[k]; sc=fn()
        if mode=='test': run(sc,OUTD+out,test=[sc['D']*0.3,sc['D']*0.55,sc['D']*0.8])
        else: run(sc,OUTD+out)
