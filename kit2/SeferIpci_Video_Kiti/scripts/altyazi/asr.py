import sys as _s, os as _o; _s.path.insert(0,_o.path.join(_o.path.dirname(_o.path.abspath(__file__)),'..','..')); from config import *
import sys,re,json,wave,numpy as np
sys.path.insert(0,'/usr/local/share/sherpa-onnx-whisper-files')
import whisper_files, sherpa_onnx
whisper_files.wrap(sherpa_onnx)
M=ASR_MODEL
rec=sherpa_onnx.OfflineRecognizer.from_whisper(encoder=M+'small-encoder.int8.onnx',decoder=M+'small-decoder.int8.onnx',tokens=M+'small-tokens.txt',language='tr',task='transcribe',num_threads=2)
w=wave.open('voice16.wav'); a=np.frombuffer(w.readframes(w.getnframes()),np.int16).astype(np.float32)/32768; SR=16000; TOT=len(a)/SR
ss=[];se=[]
for l in open('sil.txt'):
    m=re.search(r'silence_start: ([\d.]+)',l)
    if m: ss.append(float(m.group(1)))
    m=re.search(r'silence_end: ([\d.]+)',l)
    if m: se.append(float(m.group(1)))
# speech spans = between silence_end[i] and next silence_start
sil=list(zip(ss,se+[TOT]*(len(ss)-len(se))))
spans=[]; cur=0.0
for s,e in sil:
    if s-cur>0.25: spans.append([cur,s])
    cur=e
if TOT-cur>0.25: spans.append([cur,TOT])
# merge short gaps into chunks <= 25s, split anything longer
ch=[]
for s,e in spans:
    if ch and s-ch[-1][1]<0.6 and e-ch[-1][0]<12: ch[-1][1]=e
    else: ch.append([s,e])
out=[]
for s,e in ch:
    while e-s>25:
        out.append([s,s+24]); s+=24
    out.append([s,e])
res=[]
for s,e in out:
    st=rec.create_stream(); st.accept_waveform(SR,a[int(max(0,s-0.15)*SR):int(min(TOT,e+0.15)*SR)]); rec.decode_stream(st)
    t=st.result.text.strip(); res.append(dict(s=round(s,2),e=round(e,2),t=t)); print(f"{s:7.2f}-{e:7.2f} {t}",flush=True)
json.dump(res,open('asr.json','w'),ensure_ascii=False,indent=1)
