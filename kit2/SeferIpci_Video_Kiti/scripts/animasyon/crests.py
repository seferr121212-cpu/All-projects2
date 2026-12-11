from common import *
def badge(img,d=96,pad=0.14):
    img=img.convert('RGBA')
    S=d*4; im=Image.new('RGBA',(S+40,S+40),(0,0,0,0)); dr=ImageDraw.Draw(im)
    dr.ellipse((20,20,20+S,20+S),fill=(248,248,248,255))
    inner=int(S*(1-2*pad)); r=min(inner/img.width,inner/img.height)
    lg=img.resize((max(1,int(img.width*r)),max(1,int(img.height*r))),Image.LANCZOS)
    im.alpha_composite(lg,(20+(S-lg.width)//2,20+(S-lg.height)//2))
    ring=Image.new('RGBA',im.size,(0,0,0,0)); ImageDraw.Draw(ring).ellipse((20,20,20+S,20+S),outline=(255,214,0,255),width=14)
    im.alpha_composite(ring)
    return im.resize(((S+40)//4,(S+40)//4),Image.LANCZOS)
def pair(a,b,d=96):
    A_,B_=badge(a,d),badge(b,d)
    gap=70; w=A_.width+gap+B_.width
    out=Image.new('RGBA',(w,A_.height),(0,0,0,0))
    out.alpha_composite(A_,(0,0)); out.alpha_composite(B_,(A_.width+gap,0))
    dr=ImageDraw.Draw(out); dr.text((A_.width+gap//2,A_.height//2+2),'–',font=A(60),fill=(245,245,245,255),anchor='mm')
    return out
def crest(name):
    bjk,lev=load_logos()
    if name=='lev': return lev
    if name=='bjk': return bjk
    if name=='celje': return Image.open(U+'33741a9c-image.jpg').convert('RGB')
    if name=='dinamo': return Image.open(U+'5ec71078-image.png').convert('RGBA')
