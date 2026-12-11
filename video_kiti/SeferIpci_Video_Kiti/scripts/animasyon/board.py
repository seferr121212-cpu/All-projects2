import sys as _s, os as _o; _s.path.insert(0,_o.path.join(_o.path.dirname(_o.path.abspath(__file__)),'..','..')); from config import *
import sys
from common import *
bg=BG()
RED=(227,34,33); WHITE=(245,245,245); YEL=(255,214,0); GREY=(150,150,156); ORG=(255,140,40)
board=Image.open(GIRDILER+'0d5656be-image.png').convert('RGB')
BX,BY,BS=150,190,1.38
BWc,BHc=int(842*BS),int(545*BS)
bigb=board.resize((BWc,BHc),Image.LANCZOS)
bmask=rr_mask(BWc,BHc,24)
# critical zone in board px
ZX0,ZY0,ZX1,ZY1=364,190,474,316
INX,INY,INS=1385,205,380
crop=board.crop((ZX0-30,ZY0-18,ZX1+30,ZY1+18)); 
cr=INS/crop.width; crop=crop.resize((INS,int(crop.height*cr)),Image.LANCZOS); INH=crop.height
def tagi(text,col=YEL,fg=(10,10,10),sz=40):
    f=A(sz); bb=f.getbbox(text); tw=bb[2]-bb[0]
    im=Image.new('RGBA',(tw+60,sz+24),(0,0,0,0)); d=ImageDraw.Draw(im)
    d.rounded_rectangle((0,0,im.width-1,im.height-1),10,fill=col+(255,)); d.text((im.width//2,im.height//2+1),text,font=f,fill=fg,anchor='mm'); return im
def title_img(t,sz=96):
    im=Image.new('RGBA',(1100,sz+30),(0,0,0,0)); d=ImageDraw.Draw(im)
    d.text((6,sz//2+8),t,font=A(sz),fill=(0,0,0,150),anchor='lm'); d.text((0,sz//2+2),t,font=A(sz),fill=WHITE,anchor='lm'); return im
TITLE=title_img('TAKTİK TAHTASI',96); TAG=tagi('ORTA SAHA · KRİTİK BÖLGE')
def dashed_rect(d,x0,y0,x1,y1,col,w=4,dash=14,gap=9):
    for (a,b,c,e) in [(x0,y0,x1,y0),(x1,y0,x1,y1),(x1,y1,x0,y1),(x0,y1,x0,y0)]:
        L=math.hypot(c-a,e-b); n=int(L//(dash+gap))+1
        for i in range(n):
            s=i*(dash+gap); t0=s/L; t1=min(1,(s+dash)/L)
            d.line([(a+(c-a)*t0,b+(e-b)*t0),(a+(c-a)*t1,b+(e-b)*t1)],fill=col,width=w)
def legend(kind,text):
    w,h=420,84; im=Image.new('RGBA',(w,h),(0,0,0,0)); d=ImageDraw.Draw(im)
    d.rounded_rectangle((0,0,w-1,h-1),18,fill=(26,26,30,255),outline=(58,58,64,255),width=2)
    if kind=='box': dashed_rect(d,26,24,86,60,ORG+(255,),4,9,6)
    else:
        for i in range(4): d.line([(24+i*18,42),(24+i*18+10,42)],fill=(255,255,255,255),width=4)
        d.polygon([(90,42),(74,32),(74,52)],fill=(255,255,255,255))
    d.text((112,43),text,font=A(36),fill=WHITE,anchor='lm'); return im
LG=[legend('box','KRİTİK BÖLGE'),legend('arrow','PAS YÖNÜ')]
N_END=9.0
def render(t,f):
    fr=bg.frame(f)
    pt=eo3(prog(t,0,0.7)); paste_a(fr,TITLE,(150,26-int((1-pt)*40)),pt)
    pt2=eo3(prog(t,0.25,0.9)); paste_a(fr,TAG,(1770-TAG.width,64+int((1-pt2)*20)),pt2)
    # board ken burns
    ci=eo3(prog(t,0.4,1.3)); zp=eio(prog(t,2.0,8.0)); z=1.0+0.10*zp
    ww,wh=BWc/z,BHc/z; fx,fy=lerp(0.5,0.47,zp),lerp(0.5,0.48,zp)
    x0=min(max(BWc*fx-ww/2,0),BWc-ww); y0=min(max(BHc*fy-wh/2,0),BHc-wh)
    view=bigb.crop((int(x0),int(y0),int(x0+ww),int(y0+wh))).resize((BWc,BHc),Image.BILINEAR).convert('RGBA')
    ov=Image.new('RGBA',(BWc,BHc),(0,0,0,0)); od=ImageDraw.Draw(ov)
    def m(px,py): return ((px*BS-x0)/ww*BWc,(py*BS-y0)/wh*BHc)
    # scan line
    sp=prog(t,1.3,2.1)
    if 0<sp<1:
        xs=lerp(-80,BWc+80,eio(sp)); xx=np.arange(BWc)[None,:].astype(np.float32)
        band=np.clip(1-np.abs((xx-xs)/70),0,1)*np.ones((BHc,1),np.float32)
        sh=Image.new('RGBA',(BWc,BHc),(255,255,255,0)); sh.putalpha(Image.fromarray((band*120).astype(np.uint8))); ov.alpha_composite(sh)
    # ring on zone
    rp=eo3(prog(t,2.1,2.9))
    if rp>0.01:
        (ax,ay),(bx,by)=m(ZX0-8,ZY0-8),m(ZX1+8,ZY1+8)
        cx,cy=(ax+bx)/2,(ay+by)/2; hw,hh=(bx-ax)/2*rp,(by-ay)/2*rp
        pulse=0.5+0.5*math.sin(t*6.5)
        gl=Image.new('RGBA',(BWc,BHc),(0,0,0,0)); gd=ImageDraw.Draw(gl)
        gd.rounded_rectangle((cx-hw-6*pulse,cy-hh-6*pulse,cx+hw+6*pulse,cy+hh+6*pulse),14,outline=YEL+(int(255*rp),),width=7)
        gl=gl.filter(ImageFilter.GaussianBlur(8)); ov.alpha_composite(gl)
        od.rounded_rectangle((cx-hw,cy-hh,cx+hw,cy+hh),12,outline=YEL+(255,),width=5)
        ring_c=(cx,cy,hw,hh)
    view.alpha_composite(ov); view.putalpha(bmask)
    frm=Image.new('RGBA',(BWc+8,BHc+8),(0,0,0,0)); ImageDraw.Draw(frm).rounded_rectangle((0,0,BWc+7,BHc+7),28,outline=(70,70,78,255),width=3)
    paste_a(fr,frm,(BX-4,BY-4+int((1-ci)*50)),ci); paste_a(fr,view,(BX,BY+int((1-ci)*50)),ci)
    # connector + inset
    ip=prog(t,2.9,3.7)
    if ip>0:
        cx,cy,hw,hh=ring_c; sx,sy=BX+cx+hw,BY+cy
        ex,ey=INX,INY+INH//2
        lp=eo3(prog(t,2.9,3.4)); d=ImageDraw.Draw(fr)
        px,py=lerp(sx,ex,lp),lerp(sy,ey,lp)
        d.line([(sx,sy),(px,py)],fill=YEL,width=4); d.ellipse((sx-7,sy-7,sx+7,sy+7),fill=YEL)
        sc=max(0.01,back(prog(t,3.3,3.9)))
        card=Image.new('RGBA',(INS,INH),(0,0,0,0)); cc=crop.convert('RGBA'); cc.putalpha(rr_mask(INS,INH,22)); card.alpha_composite(cc)
        cd=ImageDraw.Draw(card); cd.rounded_rectangle((0,0,INS-1,INH-1),22,outline=YEL+(255,),width=5)
        pulse=0.5+0.5*math.sin(t*6.5)
        L=int(40+8*pulse)
        for (px_,py_,sx_,sy_) in [(14,14,1,1),(INS-14,14,-1,1),(14,INH-14,1,-1),(INS-14,INH-14,-1,-1)]:
            cd.line([(px_,py_),(px_+sx_*L,py_)],fill=YEL+(255,),width=5); cd.line([(px_,py_),(px_,py_+sy_*L)],fill=YEL+(255,),width=5)
        card=card.resize((max(1,int(INS*sc)),max(1,int(INH*sc))),Image.LANCZOS)
        paste_a(fr,card,(INX+INS//2-card.width//2,INY+INH//2-card.height//2),clamp(prog(t,3.3,3.6)))
        lb=tagi('YAKIN PLAN',YEL,(10,10,10),32)
        paste_a(fr,lb,(INX,INY+INH+16),eo3(prog(t,3.8,4.3)))
    # legend
    for i,l in enumerate(LG):
        s=4.4+0.4*i; ap=eo3(prog(t,s,s+0.5))
        paste_a(fr,l,(INX-20+int((1-ap)*80),INY+INH+110+i*100),ap)
    d=ImageDraw.Draw(fr); d.text((W-60,H-40),'SEFER İPÇİ',font=A(26),fill=(255,255,255,90),anchor='rm')
    fo=prog(t,N_END-0.7,N_END)
    if fo>0: fr.alpha_composite(Image.new('RGBA',(W,H),(0,0,0,int(255*fo))))
    return fr
if __name__=='__main__':
    if len(sys.argv)>1:
        for tt in [1.7,3.2,6.0]:
            render(tt,int(tt*30)).convert('RGB').save(f'{TMP}b_{tt}.jpg',quality=88)
    else:
        encode(CIKTI+'Taktik_Tahtasi.mp4',int(N_END*FPS),render)
