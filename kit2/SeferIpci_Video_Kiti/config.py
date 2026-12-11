"""Video kiti merkezi yol ayarları. Tüm betikler yolları buradan alır.
Kullanım (betiklerin başında):  from config import *   (scripts/* otomatik sys.path ayarlar, bkz. _cfg.pth notu)
"""
import os
ROOT     = os.path.dirname(os.path.abspath(__file__))
ASSETS   = os.path.join(ROOT, 'assets') + os.sep
FONTS    = ASSETS + 'fonts' + os.sep
PHOTOS   = ASSETS + 'photos' + os.sep
MASKELER = ASSETS + 'maskeler' + os.sep
KATMANLAR= ASSETS + 'katmanlar' + os.sep          # Sponsor_3D_Sag_Seffaf.mov, Abone_3D_Sag_Seffaf.mov (kullanıcıdan)
LOGO     = ASSETS + 'nexdrive_logo.png'
FON_MUZIGI = ASSETS + 'Fon_Muzigi.m4a'
GIRDILER = os.path.join(ROOT, 'girdiler') + os.sep   # eski /mnt/user-data/uploads/
CIKTI    = os.path.join(ROOT, 'cikti') + os.sep      # eski /mnt/user-data/outputs/
TMP      = os.path.join(CIKTI, 'tmp') + os.sep       # eski /tmp/ ve /home/claude/anim/ ara dosyaları
SES      = os.path.join(GIRDILER, 'ses') + os.sep    # eski /home/claude/final/ses
ANIM     = os.path.join(CIKTI, 'anim') + os.sep      # eski /home/claude/final/anim
ORNEKLER = os.path.join(ROOT, 'ornekler') + os.sep
MODELLER = os.path.join(ROOT, 'modeller') + os.sep   # Whisper: modeller/sherpa-onnx-whisper-small/
ASR_MODEL= MODELLER + 'sherpa-onnx-whisper-small' + os.sep
for _d in (CIKTI, TMP, SES, ANIM): os.makedirs(_d, exist_ok=True)
