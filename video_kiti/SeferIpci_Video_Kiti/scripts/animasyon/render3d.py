import sys as _s, os as _o; _s.path.insert(0,_o.path.join(_o.path.dirname(_o.path.abspath(__file__)),'..','..')); from config import *
import sys, subprocess, io
from playwright.sync_api import sync_playwright
from PIL import Image
from overlay import mock_bg
kind,side,D,mode=sys.argv[1],sys.argv[2],float(sys.argv[3]),sys.argv[4]
def page(p):
    b=p.chromium.launch(executable_path='/usr/bin/google-chrome',args=['--no-sandbox','--disable-gpu'])
    pg=b.new_page(viewport={'width':1920,'height':1080})
    pg.goto(f'file://{ASSETS}web/scene.html?kind={kind}&side={side}&d={D}'); pg.evaluate('document.fonts.ready'); pg.wait_for_timeout(600)
    return b,pg
def shot(pg,t):
    pg.evaluate(f'setT({t})'); return Image.open(io.BytesIO(pg.screenshot(omit_background=True))).convert('RGBA')
with sync_playwright() as p:
    b,pg=page(p); bg=mock_bg(side)
    if mode=='test':
        for t in [float(x) for x in sys.argv[5:]]:
            f=bg.copy(); f.alpha_composite(shot(pg,t)); f.convert('RGB').save(f'{TMP}d3_{kind}_{t}.jpg',quality=90)
    else:
        out=sys.argv[5]; n=int(D*30)
        if mode=='preview':
            cmd=['ffmpeg','-y','-loglevel','error','-f','rawvideo','-pix_fmt','rgb24','-s','1920x1080','-r','30','-i','-','-c:v','libx264','-preset','medium','-crf','17','-pix_fmt','yuv420p','-movflags','+faststart',out]
        else:
            cmd=['ffmpeg','-y','-loglevel','error','-f','rawvideo','-pix_fmt','rgba','-s','1920x1080','-r','30','-i','-','-c:v','prores_ks','-profile:v','4444','-pix_fmt','yuva444p10le','-vendor','apl0',out]
        pr=subprocess.Popen(cmd,stdin=subprocess.PIPE)
        for f in range(n):
            im=shot(pg,f/30)
            if mode=='preview': x=bg.copy(); x.alpha_composite(im); im=x.convert('RGB')
            pr.stdin.write(im.tobytes())
        pr.stdin.close(); pr.wait()
    b.close()
