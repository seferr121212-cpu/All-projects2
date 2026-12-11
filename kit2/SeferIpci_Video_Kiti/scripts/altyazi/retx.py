import sys as _s, os as _o; _s.path.insert(0,_o.path.join(_o.path.dirname(_o.path.abspath(__file__)),'..','..')); from config import *
import sys,wave,numpy as np
sys.path.insert(0,'/usr/local/share/sherpa-onnx-whisper-files')
import whisper_files, sherpa_onnx
whisper_files.wrap(sherpa_onnx)
M=ASR_MODEL
rec=sherpa_onnx.OfflineRecognizer.from_whisper(encoder=M+'small-encoder.int8.onnx',decoder=M+'small-decoder.int8.onnx',tokens=M+'small-tokens.txt',language='tr',task='transcribe',num_threads=2)
w=wave.open('voice16.wav'); a=np.frombuffer(w.readframes(w.getnframes()),np.int16).astype(np.float32)/32768; SR=16000
for s,e in [(42.0,51.3),(50.8,53),(131.8,137.5),(173.8,178.8),(211.8,215.6),(225,228.4),(227.9,236.6),(250.5,258.3),(258.5,267.5),(278.3,281.8),(351.5,363.5),(418.6,423.5),(468.3,472.9),(551.3,556.3),(547,556.3),(319,324.2)]:
    st=rec.create_stream(); x=np.concatenate([np.zeros(8000,np.float32),a[int(s*SR):int(e*SR)],np.zeros(16000,np.float32)]); st.accept_waveform(SR,x); rec.decode_stream(st); print(f"{s}-{e}: {st.result.text.strip()}",flush=True)
