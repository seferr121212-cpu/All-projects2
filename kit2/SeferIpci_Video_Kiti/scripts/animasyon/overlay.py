import sys as _s, os as _o; _s.path.insert(0,_o.path.join(_o.path.dirname(_o.path.abspath(__file__)),'..','..')); from config import *
import sys
from common import *
import intro as I
RED=(214,20,28); YEL=(255,214,0)
bjk,lev=load_logos()
LOGO=Image.open(LOGO).convert('RGBA')
PW=640
def card_logo(w=440,h=140):
    c=Image.new('RGBA',(w,h),(0,0,0,0)); c.paste(Image.new('RGBA',(w,h),(255,255,255,255)),(0,0),rr_mask(w,h,22))
    lg=fit(LOGO,int(h*0.62)); 
    if lg.width>w-60: lg=lg.resize((w-60,int(lg.height*(w-60)/lg.width)),Image.LANCZOS)
    c.alpha_composite(lg,((w-lg.width)//2,(h-lg.height)//2)); return c
def shadow(w,h,r=28):
    s=Image.new('RGBA',(w+120,h+120),(0,0,0,0)); s.paste((0,0,0,150),(60,70),rr_mask(w,h,r)); return s.filter(ImageFilter.GaussianBlur(22))
def panel_base(h):
    p=Image.new('RGBA',(PW,h),(0,0,0,0)); p.paste(Image.new('RGBA',(PW,h),(12,12,15,226)),(0,0),rr_mask(PW,h,28))
    d=ImageDraw.Draw(p); d.rounded_rectangle((0,0,12,h-1),6,fill=RED+(255,)); return p
def tag(txt,sz=38,pad=26):
    f=A(sz); w=int(ImageDraw.Draw(Image.new('RGBA',(1,1))).textlength(txt,font=f))+2*pad
    im=Image.new('RGBA',(w,sz+22),(0,0,0,0)); d=ImageDraw.Draw(im); d.rounded_rectangle((0,0,w-1,sz+21),10,fill=YEL+(255,)); d.text((w//2,(sz+22)//2+1),txt,font=f,fill=(10,10,10),anchor='mm'); return im
def fade(im,a):
    if a>=0.999: return im
    im=im.copy(); im.putalpha(im.split()[3].point(lambda v:int(v*a))); return im
def sc(im,s):
    return im.resize((max(1,int(im.width*s)),max(1,int(im.height*s))),Image.LANCZOS)
def place(frame,im,x,y,a=1.0):
    if a<=0.003: return
    im=fade(im,a); frame.alpha_composite(im,(int(x),int(y))) if 0<=x and 0<=y and x+im.width<=W and y+im.height<=H else frame.paste(im,(int(x),int(y)),im)
def slide(t,a,b,dist,side,out=None):
    # returns (dx, alpha) sliding from edge; out=(c,d) slide out
    p=eo3(prog(t,a,b)); k=1.0
    if out: k=1-eio(prog(t,out[0],out[1]))
    s=-1 if side=='left' else 1
    return s*dist*(1-p*k) if True else 0, clamp(p*k*1.6)

def make(kind,side,D):
    x0=70 if side=='left' else W-70-PW
    SH=shadow(PW,520 if kind=='open' else 620)
    PB=panel_base(520 if kind=='open' else 620)
    SP=card_logo(440,140); SPS=card_logo(360,112)
    BJK=fit(bjk,170); LEV=fit(lev,170)
    pan_y=230 if kind=='open' else 200
    def render(t,f):
        fr=Image.new('RGBA',(W,H),(0,0,0,0))
        po=(D-0.8,D-0.1)
        dx,al=slide(t,0.5,1.2,PW+120,side,po)
        px=x0+dx
        if al>0.01:
            PH_=PB.height
            place(fr,SH,px-60,pan_y-50,al)
            p=PB.copy(); d=ImageDraw.Draw(p)
            if kind=='open':
                a=eo3(prog(t,1.0,1.5)); p.alpha_composite(fade(tag('AVRUPA LİGİ'),a),(40,34+int((1-a)*14)))
                for im,cx,t0 in ((LEV,170,1.4),(BJK,470,1.6)):
                    s=back(prog(t,t0,t0+0.5)); 
                    if s>0.02:
                        i2=sc(im,s); p.alpha_composite(i2,(cx-i2.width//2,230-i2.height//2))
                pv=back(prog(t,1.8,2.3))
                if pv>0.02: d.text((320,230),'VS',font=A(int(66*min(pv,1.25))+1),fill=(255,255,255),anchor='mm')
                for txt,cx,t0 in (('LEVERKUSEN',170,2.1),('BEŞİKTAŞ',470,2.25)):
                    q=eo3(prog(t,t0,t0+0.45)); l=Image.new('RGBA',(300,60),(0,0,0,0)); ImageDraw.Draw(l).text((150,30),txt,font=A(40),fill=(255,255,255,int(255*q)),anchor='mm'); p.alpha_composite(l,(cx-150,342+int((1-q)*14)))
                wp=eio(prog(t,2.5,3.1))
                if wp>0.01:
                    bw=int(570*wp); d.rounded_rectangle((36,415,36+bw,495),16,fill=YEL+(255,))
                    if wp>0.9: d.text((321,456),'10 ARALIK · 23.00',font=A(58),fill=(10,10,10),anchor='mm')
            else:
                a=eo3(prog(t,1.0,1.5)); p.alpha_composite(fade(tag('MAÇ GECESİ GÖRÜŞÜRÜZ',34),a),(40,34+int((1-a)*14)))
                q=eo3(prog(t,1.4,2.0)); l=Image.new('RGBA',(PW,200),(0,0,0,0)); ld=ImageDraw.Draw(l)
                ld.text((40,10),'10 ARALIK · 23.00',font=A(70),fill=(255,255,255,int(255*q)))
                ld.text((40,100),'LEVERKUSEN – BEŞİKTAŞ',font=M(30,'ExtraBold'),fill=(255,214,0,int(255*q)))
                p.alpha_composite(l,(0,100+int((1-q)*16)))
                # abone ol satiri
                TL,TS,TB=3.0,3.9,4.8; S_=0.52
                items=[('l',340,I.CX and 0),('s',520,0),('b',130,0)]
                xs=[40,40+int(340*S_)+22,40+int(340*S_)+22+int(520*S_)+22]
                cy=330; keys=[('l1' if t>=TL else 'l0'),('s1' if t>=TS else 's0'),('b1' if t>=TB else 'b0')]
                t0s=[2.2,2.4,2.6]
                for k_,x,tc,t0 in zip(keys,xs,(TL,TS,TB),t0s):
                    im=I.BTN[k_]; s=back(prog(t,t0,t0+0.5))*S_
                    pr=0
                    if tc-0.12<=t<tc: pr=-0.08*prog(t,tc-0.12,tc)
                    elif tc<=t<tc+0.35: pr=-0.08*(1-prog(t,tc,tc+0.35))+0.10*math.sin(prog(t,tc,tc+0.35)*math.pi)
                    s*=1+pr
                    if s>0.02:
                        i2=sc(im,s)
                        if k_=='b1' and t<TB+1.2: i2=i2.rotate(22*math.sin((t-TB)*30)*math.exp(-(t-TB)*2.6),resample=Image.BICUBIC,expand=True)
                        w0=im.width*S_; p.alpha_composite(i2,(int(x+w0/2-i2.width/2),int(cy-i2.height/2)))
                    k=(t-tc)/0.6
                    if 0<=k<=1:
                        r=int(40+70*k); cxr=int(x+im.width*S_/2); d.ellipse((cxr-r,cy-r,cxr+r,cy+r),outline=YEL+(int(255*(1-k)),),width=4)
                sp=back(prog(t,5.6,6.2))
                if sp>0.02:
                    l=Image.new('RGBA',(PW,30),(0,0,0,0)); ImageDraw.Draw(l).text((PW//2,15),'BU VİDEONUN SPONSORU',font=M(24,'ExtraBold'),fill=YEL+(255,),anchor='mm')
                    p.alpha_composite(fade(l,clamp(sp)),(0,418))
                    c2=sc(SP,min(sp,1.1)*0.9); p.alpha_composite(c2,((PW-c2.width)//2+6,470+(126-c2.height)//2))
            place(fr,p,px,pan_y,al)
        if kind=='open':
            # isim bandi
            dx2,a2=slide(t,1.6,2.2,PW+120,side,(6.3,6.9))
            if a2>0.01:
                b=Image.new('RGBA',(520,124),(0,0,0,0)); bd=ImageDraw.Draw(b)
                bd.rectangle((0,0,519,86),fill=RED+(255,)); bd.text((30,45),'SEFER İPÇİ',font=A(60),fill=(255,255,255),anchor='lm')
                bd.rectangle((0,86,519,123),fill=YEL+(255,)); bd.text((30,105),'FUTBOL & SPOR',font=M(24,'ExtraBold'),fill=(10,10,10),anchor='lm')
                place(fr,b,x0+dx2,800,a2)
            # sponsor etiketi (ustte)
            dx3,a3=slide(t,2.8,3.4,PW+120,side,(9.0,9.6))
            if a3>0.01:
                b=Image.new('RGBA',(PW,170),(0,0,0,0)); bd=ImageDraw.Draw(b)
                b.alpha_composite(tag('SPONSOR',28,20),(0,0)); b.alpha_composite(SPS,(0,50))
                place(fr,b,x0+dx3,60,a3)
        return fr
    return render
def enc_overlay(path,kind,side,D):
    r=make(kind,side,D); n=int(D*FPS)
    p=subprocess.Popen(['ffmpeg','-y','-loglevel','error','-f','rawvideo','-pix_fmt','rgba','-s',f'{W}x{H}','-r',str(FPS),'-i','-',
        '-c:v','prores_ks','-profile:v','4444','-pix_fmt','yuva444p10le','-vendor','apl0',path],stdin=subprocess.PIPE)
    for f in range(n): p.stdin.write(r(f/FPS,f).tobytes())
    p.stdin.close(); p.wait()
def mock_bg(side):
    yy,xx=np.mgrid[0:H,0:W].astype(np.float32); a=np.zeros((H,W,3),np.float32)+np.array([58,62,70],np.float32)
    a+= (1-yy/H)[...,None]*np.array([20,20,22],np.float32)
    im=Image.fromarray(np.clip(a,0,255).astype(np.uint8)); d=ImageDraw.Draw(im)
    cx=1300 if side=='left' else 620
    d.ellipse((cx-130,230,cx+130,560),fill=(150,118,100)); d.rounded_rectangle((cx-330,540,cx+330,1100),120,fill=(40,44,56))
    d.text((cx,880),'ÖRNEK KADRAJ',font=M(34,'ExtraBold'),fill=(255,255,255,120),anchor='mm')
    return im.convert('RGBA')
if __name__=='__main__':
    mode,kind,side,D=sys.argv[1],sys.argv[2],sys.argv[3],float(sys.argv[4])
    if mode=='test':
        r=make(kind,side,D); bg=mock_bg(side)
        for tt in [float(x) for x in sys.argv[5:]]:
            f=bg.copy(); f.alpha_composite(r(tt,0)); f.convert('RGB').save(f'{TMP}ov_{kind}_{tt}.jpg',quality=88)
    elif mode=='preview':
        r=make(kind,side,D); bg=mock_bg(side)
        def rr(t,f):
            x=bg.copy(); x.alpha_composite(r(t,f)); return x
        encode(sys.argv[5],int(D*FPS),rr)
    else:
        enc_overlay(sys.argv[5],kind,side,D)
