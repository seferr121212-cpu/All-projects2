import sys as _s, os as _o; _s.path.insert(0,_o.path.join(_o.path.dirname(_o.path.abspath(__file__)),'..','..')); from config import *
import numpy as np,subprocess,json
SR=8000
M={'s01':['kanca'],'s03':['bas1','bas2'],'s04':['bjk'],'s05':['perf'],'s06':['sezon'],'s07':['cerny'],'s08':['profil'],'s09':['harita'],'s10':['savunma'],'s11':['zayif'],'s12':['mackarti'],'s13':['p1','p2','p3','p4','p5','p6'],'s14':['m11'],'s15':['bonservis'],'s16':['sonsoz'],'s17':['siradaki'],'s20':['kap']}
order=[l.split("'")[1].split('/')[1][:-4] for l in open('list.txt')]
def load(p): return np.frombuffer(subprocess.run(['ffmpeg','-v','error','-i',p,'-ac','1','-ar',str(SR),'-f','f32le','-'],capture_output=True).stdout,np.float32)
def vdur(p): return float(subprocess.run(['ffprobe','-v','error','-select_streams','v','-show_entries','stream=duration','-of','csv=p=0',p],capture_output=True,text=True).stdout)
parts=[]
for s in order:
    D=vdur(f'seg/{s}.mp4'); out=f'{TMP}na_{s}.wav'
    if s not in M:
        subprocess.run(['ffmpeg','-v','error','-y','-f','lavfi','-i','anullsrc=r=48000:cl=stereo','-t',str(D),out],check=True)
    else:
        full=load(f'seg/{s}.mp4'); N=1<<int(np.ceil(np.log2(len(full)*2))); F=np.fft.rfft(full,N)
        ins=[];fl=[];lab=[]
        for i,n in enumerate(M[s]):
            x=load(f'ses/{n}.wav'); c=np.fft.irfft(F*np.conj(np.fft.rfft(x,N)),N)[:len(full)]; t=np.argmax(c)/SR
            print(s,n,round(t,3))
            ins+=['-i',f'ses2/{n}.wav']; ms=int(round(t*1000)); fl.append(f'[{i}:a]adelay={ms}|{ms}[a{i}]'); lab.append(f'[a{i}]')
        fl.append(''.join(lab)+f'amix=inputs={len(lab)}:normalize=0,apad,atrim=duration={D}[v]')
        subprocess.run(['ffmpeg','-v','error','-y',*ins,'-filter_complex',';'.join(fl),'-map','[v]','-ar','48000','-ac','2',out],check=True)
    parts.append(out)
open(TMP+'na_list.txt','w').write(''.join(f"file '{p}'\n" for p in parts))
