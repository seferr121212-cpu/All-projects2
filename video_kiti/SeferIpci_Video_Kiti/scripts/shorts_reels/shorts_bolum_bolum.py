import sys as _s, os as _o; _s.path.insert(0,_o.path.join(_o.path.dirname(_o.path.abspath(__file__)),'..','..')); from config import *
import subprocess,sys
A=ANIM; S=SES; O=CIKTI
def dur(p): return float(subprocess.run(['ffprobe','-v','error','-show_entries','format=duration','-of','csv=p=0',p],capture_output=True,text=True).stdout)
def run(a): subprocess.run(['ffmpeg','-v','error','-y',*a],check=True)
ENC=['-c:v','libx264','-preset','medium','-crf','18','-r','30','-pix_fmt','yuv420p','-c:a','aac','-b:a','192k','-ar','48000','-ac','2']
def section(name,orig,o0,o1,src,s0,s1,voice,v0,v1,lead=0.3):
    sl=s1-s0; vl=v1-v0; T=max(sl,vl+lead+0.6); C=sl-1.2; P=max(T-sl,0.01); R=T/(o1-o0)
    fc=(f"[0:v]trim={o0}:{o1},setpts=(PTS-STARTPTS)*{R},fps=30,trim=duration={T}[ch];"
        f"[1:v]trim={s0}:{s1},setpts=PTS-STARTPTS,split[x][y];[x]trim=0:{C},setpts=PTS-STARTPTS,tpad=stop_mode=clone:stop_duration={P}[a1];[y]trim=start={C},setpts=PTS-STARTPTS[b1];[a1][b1]concat=n=2:v=1:a=0,scale=1080:608,trim=duration={T}[in];"
        f"[ch][in]overlay=0:656:eof_action=pass[v];"
        f"[2:a]atrim={v0}:{v1},asetpts=PTS-STARTPTS,adelay={int(lead*1000)}|{int(lead*1000)},apad,atrim=duration={T}[a]")
    run(['-i',orig,'-i',src,'-i',voice,'-filter_complex',fc,'-map','[v]','-map','[a]',*ENC,'-t',str(T),name])
    print(name,round(T,2),'chrome x',round(R,2))
def section_chrome_only(name,orig,o0,o1,voice,v0,v1,lead=0.3):
    vl=v1-v0; T=vl+lead+0.8; R=T/(o1-o0)
    fc=(f"[0:v]trim={o0}:{o1},setpts=(PTS-STARTPTS)*{R},fps=30,trim=duration={T}[v];"
        f"[1:a]atrim={v0}:{v1},asetpts=PTS-STARTPTS,adelay={int(lead*1000)}|{int(lead*1000)},apad,atrim=duration={T}[a]")
    run(['-i',orig,'-i',voice,'-filter_complex',fc,'-map','[v]','-map','[a]',*ENC,'-t',str(T),name]); print(name,round(T,2),'x',round(R,2))
def finish(parts,out,mstart):
    open('l.txt','w').write(''.join(f"file '{p}'\n" for p in parts))
    run(['-f','concat','-safe','0','-i','l.txt','-c','copy','cat.mp4'])
    T=dur('cat.mp4')
    run(['-i','cat.mp4','-i',TMP+'music_long.wav','-filter_complex',
      f"[0:a]asplit[v1][v2];[1:a]atrim=start={mstart}:duration={T},asetpts=PTS-STARTPTS,afade=t=in:d=1,afade=t=out:st={T-1.5}:d=1.5[mu];[mu][v2]sidechaincompress=threshold=0.03:ratio=4:attack=50:release=600[md];[v1][md]amix=inputs=2:normalize=0,alimiter=limit=0.97[a]",
      '-map','0:v','-map','[a]','-c:v','copy','-c:a','aac','-b:a','192k','-ar','48000','-movflags','+faststart',out])
    print(out,round(T,2))
o=O+'Shorts_Ghedjemis_15_20_Milyon.mp4'
section('a1.mp4',o,0,10,A+'00.mp4',0,dur(A+'00.mp4'),S+'kanca.wav',0,dur(S+'kanca.wav'))
section('a2.mp4',o,10,25,A+'09a.mp4',0,dur(A+'09a.mp4'),S+'bonservis.wav',0,dur(S+'bonservis.wav'))
d4=dur(A+'04b.mp4'); section('a3.mp4',o,25,37.5,A+'04b.mp4',d4-17.7,d4,S+'cerny.wav',12.45,29.2)
finish(['a1.mp4','a2.mp4','a3.mp4'],O+'Shorts_Ghedjemis_15_20_Milyon_Sesli.mp4',200)
o=O+'Shorts_Ghedjemis_Lecce_Asist.mp4'
section('b1.mp4',o,0,7,A+'07b.mp4',0,dur(A+'07b.mp4'),S+'mackarti.wav',0,dur(S+'mackarti.wav'))
section_chrome_only('b2.mp4',o,7,16.6,S+'p6.wav',0,dur(S+'p6.wav'))
finish(['b1.mp4','b2.mp4'],O+'Shorts_Ghedjemis_Lecce_Asist_Sesli.mp4',300)
