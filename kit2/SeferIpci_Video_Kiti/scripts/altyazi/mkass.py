import sys as _s, os as _o; _s.path.insert(0,_o.path.join(_o.path.dirname(_o.path.abspath(__file__)),'..','..')); from config import *
import json,subprocess,re
from PIL import ImageFont
raw=json.load(open(TMP+'offs.json'))
M={'s01':['kanca'],'s03':['bas1','bas2'],'s04':['bjk'],'s05':['perf'],'s06':['sezon'],'s07':['cerny'],'s08':['profil'],'s09':['harita'],'s10':['savunma'],'s11':['zayif'],'s12':['mackarti'],'s13':['p1','p2','p3','p4','p5','p6'],'s14':['m11'],'s15':['bonservis'],'s16':['sonsoz'],'s17':['siradaki'],'s20':['kap']}
loc={'s01':[0.3],'s03':[0.4,15.005],'s05':[1.0],'s13':[0.3,26.5,33.6,47.6,56.8,67.7],'s20':[0.8]}
order=[l.split("'")[1].split('/')[1][:-4] for l in open('list.txt')]
def vdur(p): return float(subprocess.run(['ffprobe','-v','error','-select_streams','v','-show_entries','stream=duration','-of','csv=p=0',p],capture_output=True,text=True).stdout)
st=0; anchors=[]; segstart={}
for s in order:
    segstart[s]=st
    for i,n in enumerate(M.get(s,[])):
        tr=st+loc.get(s,[0.3])[i]; anchors.append((raw[n],tr-raw[n]))
    st+=vdur(f'seg/{s}.mp4')
anchors.sort()
def fix(t):
    d=anchors[0][1]
    for r,dd in anchors:
        if r<=t+0.5: d=dd
    return t+d
f=ImageFont.truetype(FONTS+'Montserrat[wght].ttf',40)
try: f.set_variation_by_name('ExtraBold')
except Exception as e: print(e)
def w(s): return f.getlength(s)
top=[(segstart['s09'],segstart['s10']),(segstart['s15'],segstart['s16'])]
def chunks(text,maxw):
    import math
    sents=re.findall(r'[^.?!:]+[.?!:]*',text); sents=[x.strip() for x in sents if x.strip()]
    # merge short sentences
    m=[]
    for x in sents:
        if m and w(m[-1]+' '+x)<=maxw*0.75 and w(m[-1])<maxw*0.4: m[-1]+=' '+x
        else: m.append(x)
    out=[]
    for x in m:
        n=math.ceil(w(x)/maxw)
        if n<=1: out.append(x); continue
        words=x.split(); tw=w(x); cur=[]; k=1
        for wd in words:
            cur.append(wd)
            if k<n and w(' '.join(cur))>=tw*k/n-w(wd)/2:
                out.append(' '.join(cur)); cur=[]; k+=1
        if cur: out.append(' '.join(cur))
    return out
def ts(t): h=int(t//3600); m=int(t%3600//60); s=t%60; return f"{h}:{m:02d}:{s:05.2f}"
ev=[]
for l in open(ORNEKLER+'fixed.txt'):
    a,b,txt=l.rstrip('\n').split('|',2); a=fix(float(a)); b=fix(float(b))
    istop=any(x<=a<y for x,y in top)
    maxw=860 if istop else 1250
    cs=chunks(txt,maxw); tot=sum(len(c) for c in cs); t=a
    for c in cs:
        d=(b-a)*len(c)/tot; ev.append((t,t+d,'TopR' if istop else 'Bot',c)); t+=d
# small gap-fill: extend each cue end up to 0.4s if no overlap
for i in range(len(ev)-1):
    s,e,sty,c=ev[i]; ev[i]=(s,min(ev[i+1][0],e+0.4),sty,c)
hdr="""[Script Info]
ScriptType: v4.00+
PlayResX: 1920
PlayResY: 1080
WrapStyle: 0
ScaledBorderAndShadow: yes

[V4+ Styles]
Format: Name, Fontname, Fontsize, PrimaryColour, SecondaryColour, OutlineColour, BackColour, Bold, Italic, Underline, StrikeOut, ScaleX, ScaleY, Spacing, Angle, BorderStyle, Outline, Shadow, Alignment, MarginL, MarginR, MarginV, Encoding
Style: Bot,Montserrat ExtraBold,40,&H00FFFFFF,&H00FFFFFF,&H40000000,&H40000000,1,0,0,0,100,100,0,0,3,10,0,2,200,200,16,1
Style: TopR,Montserrat ExtraBold,40,&H00FFFFFF,&H00FFFFFF,&H40000000,&H40000000,1,0,0,0,100,100,0,0,3,10,0,9,960,50,52,1

[Events]
Format: Layer, Start, End, Style, Name, MarginL, MarginR, MarginV, Effect, Text
"""
open(CIKTI+'gh.ass','w').write(hdr+''.join(f"Dialogue: 0,{ts(s)},{ts(e)},{sty},,0,0,0,,{c}\n" for s,e,sty,c in ev))
print(len(ev),'cues'); print(anchors[:3],anchors[-2:])
