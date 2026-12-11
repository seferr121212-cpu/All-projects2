import sys as _s, os as _o; _s.path.insert(0,_o.path.join(_o.path.dirname(_o.path.abspath(__file__)),'..','..')); from config import *
import sys, os
from common import *
RED=(230,30,30); YEL=(255,214,0); GREY=(60,60,66)
D=8.0
cover=Image.open(GIRDILER+'kapak.png').convert('RGB').resize((W,H),Image.LANCZOS)
cov=np.array(cover)
blur=cv2.GaussianBlur(cov,(0,0),14)
S=4  # supersample for icons

def icon_thumb(col,sz=110):
    c=Image.new('RGBA',(sz*S,sz*S),(0,0,0,0)); d=ImageDraw.Draw(c); u=sz*S/100
    def P(pts): return [(x*u,y*u) for x,y in pts]
    d.rounded_rectangle((6*u,44*u,26*u,92*u),int(4*u),fill=col)
    d.polygon(P([(32,46),(44,22),(50,8),(60,8),(64,16),(60,38),(88,38),(94,46),(92,58),(88,66),(86,78),(80,88),(36,88),(32,84)]),fill=col)
    return c.resize((sz,sz),Image.LANCZOS)
def icon_bell(col,sz=110):
    c=Image.new('RGBA',(sz*S,sz*S),(0,0,0,0)); d=ImageDraw.Draw(c); u=sz*S/100
    d.ellipse((30*u,10*u,70*u,50*u),fill=col)
    d.polygon([(30*u,30*u),(70*u,30*u),(82*u,72*u),(18*u,72*u)],fill=col)
    d.rounded_rectangle((12*u,68*u,88*u,78*u),int(5*u),fill=col)
    d.ellipse((42*u,78*u,58*u,94*u),fill=col)
    return c.resize((sz,sz),Image.LANCZOS)
def icon_check(col,sz=60):
    c=Image.new('RGBA',(sz*S,sz*S),(0,0,0,0)); d=ImageDraw.Draw(c); u=sz*S/100
    d.line([(14*u,54*u),(40*u,78*u),(88*u,22*u)],fill=col,width=int(14*u),joint='curve')
    return c.resize((sz,sz),Image.LANCZOS)
TH={k:icon_thumb(c) for k,c in {'w':(255,255,255,255),'k':(15,15,15,255)}.items()}
BE={k:icon_bell(c) for k,c in {'w':(255,255,255,255),'y':YEL+(255,)}.items()}
CK=icon_check((255,255,255,255))

def pill(w,h,fill,r=None):
    im=Image.new('RGBA',(w,h),(0,0,0,0)); ImageDraw.Draw(im).rounded_rectangle((0,0,w-1,h-1),r or h//2,fill=fill)
    return im

def put(layer,im,cx,cy,sc=1.0,al=1.0,rot=0):
    if sc<=0.01 or al<=0.01: return
    if sc!=1.0: im=im.resize((max(1,int(im.width*sc)),max(1,int(im.height*sc))),Image.LANCZOS)
    if rot: im=im.rotate(rot,resample=Image.BICUBIC,expand=True)
    if al<1: im=im.copy(); im.putalpha(im.split()[3].point(lambda v:int(v*al)))
    layer.alpha_composite(im,(int(cx-im.width/2),int(cy-im.height/2)))

def btn_like(active,t_click,t):
    w,h=340,130; im=pill(w,h,YEL+(255,) if active else (255,255,255,255))
    th=TH['k']; im.alpha_composite(th,(30,10))
    d=ImageDraw.Draw(im); d.text((172,h//2+2),'BEĞEN',font=A(56),fill=(15,15,15),anchor='lm')
    return im
def btn_sub(active):
    w,h=520,130; im=pill(w,h,GREY+(255,) if active else RED+(255,)); d=ImageDraw.Draw(im)
    if active:
        im.alpha_composite(CK,(36,35)); d.text((120,h//2+2),'ABONE OLUNDU',font=A(46),fill=(255,255,255),anchor='lm')
    else:
        d.text((w//2,h//2+2),'ABONE OL',font=A(62),fill=(255,255,255),anchor='mm')
    return im
def btn_bell(active):
    im=pill(130,130,YEL+(255,) if active else (90,90,96,255))
    im.alpha_composite(icon_bell((15,15,15,255) if active else (255,255,255,255)),(10,10))
    return im

CX={'like':600,'sub':1085,'bell':1425}; CY=700
def cursor_img():
    c=Image.new('RGBA',(120,150),(0,0,0,0)); d=ImageDraw.Draw(c)
    pts=[(10,6),(10,100),(34,78),(50,118),(68,110),(52,72),(86,72)]
    d.polygon(pts,fill=(255,255,255),outline=(0,0,0)); d.line(pts+[pts[0]],fill=(0,0,0),width=4)
    return c
CUR=cursor_img()
T_LIKE,T_SUB,T_BELL=3.9,5.1,6.1
BTN={k:v for k,v in dict(l0=btn_like(False,0,0),l1=btn_like(True,0,0),s0=btn_sub(False),s1=btn_sub(True),b0=btn_bell(False),b1=btn_bell(True)).items()}

def bg_frame(t):
    z=1.0+0.07*prog(t,0,D)
    cw,ch=W/z,H/z; x0=(W-cw)/2; y0=(H-ch)/2
    M_=np.float32([[z,0,-x0*z],[0,z,-y0*z]])
    a=cv2.warpAffine(cov,M_,(W,H),flags=cv2.INTER_LINEAR); b=cv2.warpAffine(blur,M_,(W,H),flags=cv2.INTER_LINEAR)
    k=eio(prog(t,1.5,2.2))*(1-eio(prog(t,7.1,7.7)))
    out=(a*(1-k)+(b*0.42)*k).astype(np.uint8)
    return Image.fromarray(out).convert('RGBA')

def render(t,f):
    im=bg_frame(t); lay=Image.new('RGBA',(W,H),(0,0,0,0)); d=ImageDraw.Draw(lay)
    out=1-eio(prog(t,6.9,7.25))
    # title
    ta=eo3(prog(t,1.9,2.5))*out
    if ta>0.01:
        oy=int((1-eo3(prog(t,1.9,2.5)))*40)
        tag=Image.new('RGBA',(W,340),(0,0,0,0)); td=ImageDraw.Draw(tag)
        td.rounded_rectangle((W//2-330,0,W//2+330,64),12,fill=YEL+(255,)); td.text((W//2,34),'SEFER İPÇİ – FUTBOL & SPOR',font=A(40),fill=(10,10,10),anchor='mm')
        td.text((W//2,160),'VİDEOYU BEĞENMEYİ VE',font=A(92),fill=(255,255,255),anchor='mm')
        td.text((W//2,250),'ABONE OLMAYI UNUTMA',font=A(92),fill=YEL,anchor='mm')
        tag.putalpha(tag.split()[3].point(lambda v:int(v*ta))); lay.alpha_composite(tag,(0,225+oy))
    # buttons
    like_on=t>=T_LIKE; sub_on=t>=T_SUB; bell_on=t>=T_BELL
    def pop(t0,tc):
        s=back(prog(t,t0,t0+0.5));
        if tc and t>=tc: s*=1+0.0
        pr=0.0
        if tc and tc-0.12<=t<tc: pr=-0.08*prog(t,tc-0.12,tc)
        elif tc and tc<=t<tc+0.35: pr=-0.08*(1-prog(t,tc,tc+0.35))+0.10*math.sin(prog(t,tc,tc+0.35)*math.pi)
        return max(0,s)*(1+pr)
    put(lay,BTN['l1' if like_on else 'l0'],CX['like'],CY,pop(2.2,T_LIKE),out)
    put(lay,BTN['s1' if sub_on else 's0'],CX['sub'],CY,pop(2.45,T_SUB),out)
    # bell with ring
    rot=0
    if bell_on and t<T_BELL+1.3:
        k=t-T_BELL; rot=22*math.sin(k*30)*math.exp(-k*2.6)
    put(lay,BTN['b1' if bell_on else 'b0'],CX['bell'],CY,pop(2.7,T_BELL),out,rot=rot)
    # click rings
    for tc,cx in ((T_LIKE,CX['like']),(T_SUB,CX['sub']),(T_BELL,CX['bell'])):
        k=(t-tc)/0.6
        if 0<=k<=1:
            r=int(70+120*k); a=int(255*(1-k))
            d.ellipse((cx-r,CY-r,cx+r,CY+r),outline=YEL+(a,),width=6)
    # sparkle thumbs / confetti on like
    kk=(t-T_LIKE)/1.0
    if 0<=kk<=1:
        for i in range(8):
            ang=i*math.pi/4+0.3; r=90+160*eo3(kk); x=CX['like']+math.cos(ang)*r; y=CY-40+math.sin(ang)*r*0.8
            s=int(14*(1-kk))+2; d.ellipse((x-s,y-s,x+s,y+s),fill=YEL+(int(255*(1-kk)),))
    # notification bubble on bell
    if bell_on:
        a=eo3(prog(t,T_BELL+0.15,T_BELL+0.5))*out
        bx,by=CX['bell']+52,CY-52; rr=int(26*back(prog(t,T_BELL+0.15,T_BELL+0.6))*(1 if out>0.99 else 0))
        if rr>1: d.ellipse((bx-rr,by-rr,bx+rr,by+rr),fill=RED+(255,),outline=(255,255,255,255),width=4);
        if rr>20: d.text((bx,by+1),'1',font=A(30),fill=(255,255,255),anchor='mm')
    # cursor path
    pts=[(3.0,(1550,980)),(T_LIKE-0.15,(CX['like']+40,CY+30)),(T_LIKE+0.5,(CX['like']+40,CY+30)),(T_SUB-0.15,(CX['sub']+60,CY+30)),(T_SUB+0.5,(CX['sub']+60,CY+30)),(T_BELL-0.15,(CX['bell']+10,CY+30)),(T_BELL+0.6,(CX['bell']+10,CY+30)),(7.0,(1700,900))]
    cx,cy=pts[0][1]
    for (t0,p0),(t1,p1) in zip(pts,pts[1:]):
        if t0<=t<=t1:
            e=eio((t-t0)/(t1-t0)); cx=lerp(p0[0],p1[0],e); cy=lerp(p0[1],p1[1],e); break
    else:
        if t>pts[-1][0]: cx,cy=pts[-1][1]
    ca=eo3(prog(t,3.0,3.3))*out
    cs=1.0
    for tc in (T_LIKE,T_SUB,T_BELL):
        if tc-0.1<=t<tc+0.15: cs=0.88
    if ca>0.01:
        c=CUR.resize((int(CUR.width*cs),int(CUR.height*cs)),Image.LANCZOS)
        if ca<1: c=c.copy(); c.putalpha(c.split()[3].point(lambda v:int(v*ca)))
        lay.alpha_composite(c,(int(cx-10),int(cy-6)))
    im.alpha_composite(lay)
    fade=prog(t,0,0.4)*(1-prog(t,D-0.35,D))
    return Image.blend(Image.new('RGBA',(W,H),(0,0,0,255)),im,fade)

if __name__=='__main__':
    if sys.argv[1]=='test':
        for tt in (1.0,2.8,4.2,5.5,6.5,7.4):
            render(tt,0).convert('RGB').save(f'{TMP}intro_{tt}.jpg',quality=88)
    else:
        encode(CIKTI+'Giris_Abone_Ol_Begen.mp4',int(D*FPS),render)
