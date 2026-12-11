"""Sefer'in sesini klonlayıp Türkçe metin okutur (Chatterbox Multilingual, MIT lisans, Türkçe destekli).
Kurulum:  pip install chatterbox-tts   (GPU varsa çok daha hızlı; CPU'da yavaş ama çalışır)
Referans: ses_ornek/referans.wav  -> Sefer'in temiz, gürültüsüz, 10-20 sn'lik tek bir kaydı (HyperX mikrofonla).
Kullanım: python ses_klonu.py "Okunacak metin" cikti/ses.wav
KURALLAR:
 - Sadece Sefer'in KENDİ sesi klonlanır. Başka birinin (gazeteci, oyuncu, yorumcu) sesi ASLA klonlanmaz.
 - Klon ses; eksik kalan kısa cümleleri, düzeltmeleri ve dublajı tamamlamak içindir. Asıl yorumlar Sefer'in gerçek kaydıdır.
 - Üretilen her klon dosyasını Sefer'e dinlet, onay almadan videoya koyma.
"""
import sys, torch, torchaudio as ta
from chatterbox.mtl_tts import ChatterboxMultilingualTTS
import os; REF = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "ses_ornek", "referans.wav")
dev = "cuda" if torch.cuda.is_available() else "cpu"
model = ChatterboxMultilingualTTS.from_pretrained(device=dev)
metin, cikis = sys.argv[1], sys.argv[2]
wav = model.generate(metin, language_id="tr", audio_prompt_path=REF, exaggeration=0.5, cfg_weight=0.5)
ta.save(cikis, wav, model.sr)
print("ok", cikis)
