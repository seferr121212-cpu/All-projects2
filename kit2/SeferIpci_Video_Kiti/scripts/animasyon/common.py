import sys as _s, os as _o; _s.path.insert(0,_o.path.join(_o.path.dirname(_o.path.abspath(__file__)),'..','..')); from config import *
import numpy as np, glob, math, subprocess, cv2
from PIL import Image, ImageDraw, ImageFont, ImageFilter, ImageChops
W,H,FPS=1920,1080,30
# EKSIK_OK=1 ise girdiler/ içinde olmayan görseller gri yer tutucuyla değiştirilir (sadece şablon testi için).
if os.environ.get('EKSIK_OK'):
    _open=Image.open
    def _safe_open(fp,*a,**k):
        if isinstance(fp,str) and not os.path.exists(fp):
            print('UYARI: eksik girdi ->',os.path.relpath(fp,ROOT),file=_s.stderr)
            return Image.new('RGBA',(600,600),(90,90,96,255))
        return _open(fp,*a,**k)
    Image.open=_safe_open

ANTON=FONTS+'Anton-Regular.ttf'
MONT=FONTS+'Montserrat[wght].ttf'
_c={}
def A(sz):
    k=('a',sz)
    if k not in _c: _c[k]=ImageFont.truetype(ANTON,sz)
    return _c[k]
def M(sz,w='ExtraBold'):
    k=('m',sz,w)
    if k not in _c:
        f=ImageFont.truetype(MONT,sz)
        try: f.set_variation_by_name(w)
        except Exception: pass
        _c[k]=f
    return _c[k]
def clamp(x): return max(0.0,min(1.0,x))
def prog(t,a,b): return clamp((t-a)/(b-a))
def eo3(x): return 1-(1-x)**3
def eio(x): return 3*x*x-2*x**3
def back(x):
    c1=1.70158;c3=c1+1
    return 1+c3*(x-1)**3+c1*(x-1)**2
def lerp(a,b,x): return a+(b-a)*x
U=GIRDILER
def load_logos(rb=30,hl=62):
    bjk=Image.open(U+'9de55385-image.jpg').convert('RGB')
    m=Image.new('L',bjk.size,0); ImageDraw.Draw(m).ellipse((0,0,bjk.width-1,bjk.height-1),fill=255)
    bjk=bjk.convert('RGBA'); bjk.putalpha(m)
    lev=Image.open(U+'df0885ea-image.png').convert('RGB')
    a=np.array(lev); h,w=a.shape[:2]
    ff=a.copy(); msk=np.zeros((h+2,w+2),np.uint8)
    for pt in [(0,0),(w-1,0),(0,h-1),(w-1,h-1)]:
        cv2.floodFill(ff,msk,pt,(0,255,0),(12,12,12),(12,12,12),cv2.FLOODFILL_FIXED_RANGE)
    bgm=(ff[:,:,1]==255)&(ff[:,:,0]==0)&(ff[:,:,2]==0)
    alpha=cv2.GaussianBlur(np.where(bgm,0,255).astype(np.uint8),(3,3),0)
    lev=Image.fromarray(np.dstack([a,alpha]))
    return bjk,lev
def fit(img,h):
    r=h/img.height
    return img.resize((max(1,int(img.width*r)),h),Image.LANCZOS)
def paste_a(dst,img,pos,alpha=1.0):
    if alpha<=0.003: return
    if alpha<0.999:
        a=img.split()[3].point(lambda v:int(v*alpha))
        img=img.copy(); img.putalpha(a)
    dst.alpha_composite(img,(int(pos[0]),int(pos[1]))) if (pos[0]>=0 and pos[1]>=0 and pos[0]+img.width<=dst.width and pos[1]+img.height<=dst.height) else dst.paste(img,(int(pos[0]),int(pos[1])),img)
def rr_mask(w,h,r):
    m=Image.new('L',(w,h),0); ImageDraw.Draw(m).rounded_rectangle((0,0,w-1,h-1),r,fill=255); return m
class BG:
    def __init__(s):
        yy,xx=np.mgrid[0:H,0:W].astype(np.float32)
        base=np.zeros((H,W,3),np.float32)+np.array([9,9,11],np.float32)
        g=np.exp(-(((xx-1550)**2+(yy-1000)**2)/(2*520**2)))
        base+=g[...,None]*np.array([95,8,12],np.float32)
        g2=np.exp(-(((xx-150)**2+(yy-60)**2)/(2*420**2)))
        base+=g2[...,None]*np.array([30,30,34],np.float32)
        s.base=base
        P=90
        yy2,xx2=np.mgrid[0:H,0:W+P].astype(np.float32)
        s.stripes=(((xx2+yy2*0.577)%P)<2.2).astype(np.float32)*13
        vig=1-0.35*(((xx-W/2)/(W/2))**2+((yy-H/2)/(H/2))**2)
        s.vig=np.clip(vig,0.4,1)[...,None]
    def frame(s,f):
        off=int((f*0.9)%90)
        a=s.base+s.stripes[:,off:off+W,None]
        a=np.clip(a*s.vig,0,255).astype(np.uint8)
        return Image.fromarray(a).convert('RGBA')
def encode(path,n,render,fps=FPS):
    p=subprocess.Popen(['ffmpeg','-y','-loglevel','error','-f','rawvideo','-pix_fmt','rgb24','-s',f'{W}x{H}','-r',str(fps),'-i','-',
        '-c:v','libx264','-preset','medium','-crf','17','-pix_fmt','yuv420p','-movflags','+faststart',path],stdin=subprocess.PIPE)
    for f in range(n):
        im=render(f/fps,f).convert('RGB')
        p.stdin.write(im.tobytes())
    p.stdin.close(); p.wait()

def circle_crop(im,inset=0):
    im=im.convert('RGBA'); w,h=im.size
    m=Image.new('L',(w*4,h*4),0); ImageDraw.Draw(m).ellipse((inset*4,inset*4,w*4-1-inset*4,h*4-1-inset*4),fill=255)
    m=m.resize((w,h),Image.LANCZOS); im.putalpha(m); return im
def white_to_alpha(img,tol=14):
    a=np.array(img.convert('RGB')); h,w=a.shape[:2]
    ff=a.copy(); msk=np.zeros((h+2,w+2),np.uint8)
    for pt in [(0,0),(w-1,0),(0,h-1),(w-1,h-1)]:
        cv2.floodFill(ff,msk,pt,(0,255,0),(tol,)*3,(tol,)*3,cv2.FLOODFILL_FIXED_RANGE)
    bgm=(ff[:,:,1]==255)&(ff[:,:,0]==0)&(ff[:,:,2]==0)
    alpha=cv2.GaussianBlur(np.where(bgm,0,255).astype(np.uint8),(3,3),0)
    return Image.fromarray(np.dstack([a,alpha]))
def load_extra():
    juve=circle_crop(Image.open(U+'28137727-image.png').convert('RGB'),inset=1)
    ben=white_to_alpha(Image.open(U+'a23c542a-image.jpg'))
    tsg=circle_crop(Image.open(U+'405778d4-image.png').convert('RGB'),inset=0)
    return {'JUV':juve,'BEN':ben,'TSG':tsg}

def load_extra2():
    U2=GIRDILER
    bou=white_to_alpha(Image.open(U2+'15a35244-image.png').convert('RGB'))
    ftc=white_to_alpha(Image.open(U2+'5764b400-image.png').convert('RGB'))
    un=Image.open(U2+'93a2a02d-image.png').convert('RGBA').crop((165,0,435,293))
    m=rr_mask(un.width,un.height,22); un.putalpha(m)
    nec=white_to_alpha(Image.open(U2+'d2bb1251-image.png').convert('RGB'))
    return {'BOU':bou,'FTC':ftc,'USG':un,'NEC':nec}
