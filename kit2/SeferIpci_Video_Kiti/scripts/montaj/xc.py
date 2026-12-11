import sys as _s, os as _o; _s.path.insert(0,_o.path.join(_o.path.dirname(_o.path.abspath(__file__)),'..','..')); from config import *
import numpy as np,subprocess,json
SR=8000
full=np.fromfile(TMP+'full.raw',np.float32)
def load(p): return np.frombuffer(subprocess.run(['ffmpeg','-v','error','-i',p,'-ac','1','-ar',str(SR),'-f','f32le','-'],capture_output=True).stdout,np.float32)
names=[l.split()[0] for l in open(TMP+'map.txt')]
N=1<<int(np.ceil(np.log2(len(full)*2))); F=np.fft.rfft(full,N)
res={}
for n in names:
    x=load(f'ses/{n}.wav'); c=np.fft.irfft(F*np.conj(np.fft.rfft(x,N)),N)[:len(full)]
    k=int(np.argmax(c)); en=np.sqrt(np.sum(x**2)*np.sum(full[k:k+len(x)]**2))
    res[n]=k/SR; print(n,round(k/SR,3),round(c[k]/en,3))
json.dump(res,open(TMP+'offs.json','w'))
