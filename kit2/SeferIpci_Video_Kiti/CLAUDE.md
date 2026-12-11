# Sefer İpçi – Futbol & Spor · Video Kiti (Claude Code talimatları)

Bu klasör, "SEFER İPÇİ – FUTBOL & SPOR" YouTube kanalının videolarını üretmek için kullanılan araç takımıdır.
Sen (Claude Code) bu kitle animasyon sahnelerini çizer, ses kayıtlarını yerleştirir, altyazı basar,
Shorts/Reels çıkarır ve kapak hazırlarsın. **Kullanıcıyla her zaman Türkçe, samimi ("knk") konuş.**

## 1. Kurulum (Windows, ilk seferde bir kez)
Eksik olanları kur, sonra `ffmpeg -version` ve `python --version` ile doğrula:
```
winget install Gyan.FFmpeg
winget install Python.Python.3.12
pip install pillow numpy opencv-python cairocffi sherpa-onnx
```
- Konuşmayı yazıya dökmek için Whisper modeli: https://github.com/k2-fsa/sherpa-onnx/releases/download/asr-models/sherpa-onnx-whisper-small.tar.bz2
  (indir, `modeller/` klasörüne aç). Türkçe için `language='tr'`.
- Betiklerdeki yollar eski çalışma ortamından kaldı (`/home/claude/...`, `/mnt/user-data/...`, `/tmp/...`).
  **İlk iş:** bunları bu klasöre göre göreli yollara çevir (`assets/`, `girdiler/`, `cikti/`) ve bir `config.py` içinde topla.
- Büyük saydam katmanlar pakette yok (çok büyük). Kullanıcıda var: `Sponsor_3D_Sag_Seffaf.mov`, `Abone_3D_Sag_Seffaf.mov`.
  Bunları `assets/katmanlar/` içine koymasını iste.

## 2. Kanal kuralları (değişmez)
- **Dil:** Videolar Türkçe. Altyazılar Türkçe.
- **Sponsor:** NexDrive Engineering. Her animasyonda sol altta küçük **beyaz NexDrive logosu** (`assets/nexdrive_logo.png`).
  "Sponsor" kelimesi yazılmaz.
- **Kamera sadece 3 yerde:** başlangıç (kameralı giriş), performans indeksi tablosu, bitiş ekranı.
  Başka hiçbir sahneye kamera kutusu ekleme. Kullanıcı bu konuda çok net.
- **Giriş/kapanış düzeni (Leverkusen düzeni):** solda kırmızı çerçeveli dikey kamera kutusu (746x910, köşe 22),
  sağ üstte kapak kartı, NexDrive 3D sponsor katmanı (x0.74 ölçek, (600,310)),
  Beğen/Abone 3D katmanı (x0.474 ölçek, (978,471)).
- **Kapak:** Kullanıcı HER kapakta olur (sağda), oyuncu solda. Başlık fontu Barlow Condensed BlackItalic.
  Armalar arka plansız. Yarı saydam koyu etiket ("GÜNDEMDEKİ OYUNCU"). Bkz. `scripts/animasyon/thumb.py`.
- **Hedef süre:** uzun video 7-10 dk.
- **Transfer haberleri:** Sadece Ogün Şahinoğlu, Ertan Süzgün, Sercan Dikme, Fırat Günayer, Efecan Öztaş, Serkan Morova
  haber yaptıysa haber say. Foot Mercato ve diğer kaynaklar sayılmaz.
- **Kullanıcının yorumları videoya kısaltılmadan girer.**
- Kullanıcı bir oyuncuyu listeye bilerek koymadıysa (örn. Ballet) ekleme.

## 3. Görsel stil
- Çözünürlük 1920x1080, 30 fps. Kodlama: `libx264 -preset medium -crf 18 -pix_fmt yuv420p`, ses AAC 192k 48 kHz stereo.
- Renkler: sarı (255,214,0), kırmızı (214,20,28), beyaz (245,245,245), gri (175,175,182). Koyu kırmızı-siyah gradyan arka plan.
- Başlık fontu Bebas/Barlow; metin fontu Montserrat ExtraBold.
- Sahne şablonları: `scripts/animasyon/gh.py` (Ghedjemis videosu, en güncel örnek). Her sahne bir fonksiyon (S0, S1, S2...),
  `SCENES` sözlüğünden adıyla çağrılır. Ortam değişkenleri:
  - `SCALE=1.6` → animasyonu 1.6 kat yavaşlatır (sahneyi ses süresine uydurmak için)
  - `OUT=yol.mp4` → çıktı yolu
  - `KDUR=26.2,7.1,...` → maç kesitlerinde her pozisyonun süresi
  - Örnek: `SCALE=2.32 OUT=cikti/02.mp4 python gh.py 02_Besiktas_Sag_Kanatlari`

## 4. Uzun video montaj akışı
1. **Ses kayıtları gelir** (her sahne için ayrı .m4a). İşleme zinciri:
   `highpass=f=70,loudnorm=I=-14:TP=-1.5:LRA=11`. **Gürültü azaltma (afftdn) KULLANMA**, sesi boğuyor; kullanıcı şikayet etti.
2. **Her sahneyi sesin süresine göre çiz:** `SCALE = (ses_süresi + 0.9) / sahne_süresi`. Ses sahneye 0.3 sn gecikmeyle girer.
3. Ses animasyondan uzun kalırsa son kareyi dondur ama **kararma (fade-out) öncesindeki kareyi** dondur, sonra kararmayı ekle
   (`scripts/montaj/fix.sh` içindeki `voiced()` fonksiyonu). Yoksa ekran simsiyah kalır.
4. Kameralı bölümler: kamera kaydı `crop=740:903:640:177`, `scale=746:910`, yuvarlatılmış maske `assets/maskeler/m_port.png`.
   Performans tablosundaki küçük kamera: 462x364 (`m_tab.png`). Bitiş ekranındaki "Sıradaki video" çerçevesi 592x330
   (`m_next.png`), içine bir Shorts oynatılır.
5. Tüm parçaları **aynı kodlama ayarlarıyla** üret, `concat` demuxer ile `-c copy` birleştir.
6. **Ses senkronu:** Birleştirme noktalarında AAC kayması olur. Sesi tek parça yerleştirme; her sahnenin içinde ayrı yerleştir
   (`scripts/montaj/segaud.py`), sonra birleştir.
7. **Fon müziği:** `assets/Fon_Muzigi.m4a`, `volume=-11dB`, konuşmaya göre bastırma (`sidechaincompress threshold=0.03 ratio=4`).
   Kullanıcı müziğin kısık olmasını istiyor.

## 5. Altyazı
1. Sesi 16 kHz mono'ya çevir, sessizlik tespitiyle parçala, Whisper (sherpa-onnx, small, `tr`) ile yazıya dök (`scripts/altyazi/asr.py`).
2. **Otomatik çıktı hatalı olur.** İsimleri ve futbol terimlerini elle düzelt (Ghedjemis, Černý, Trossard, Transfermarkt vb.),
   anlamadığın yeri uydurma, kullanıcıya sor. Örnek düzeltilmiş metin: `ornekler/fixed.txt`.
3. ASS üret (`scripts/altyazi/mkass.py`): Montserrat ExtraBold 44, yarı saydam siyah kutu, alt orta.
   Alt kısmı dolu sahnelerde (oyun haritası, bonservis) sağ üste al. Satırları dengeli böl, en fazla ~1250 px.
4. Videoya bas: `subtitles=gh.ass:fontsdir=assets/fonts`.

## 6. Shorts ve Reels
- **Shorts (YouTube):** 1080x1920. Üstte etiket + başlık, ortada 1080x608 sahne (y=656), altta bulanık arka plan,
  "Tam analiz kanalda" butonu ve logo. **Her bölüm kendi ses kaydıyla eşleşmeli** ve sahne o kaydın süresine göre zamanlanmalı
  (`scripts/shorts_reels/shorts_bolum_bolum.py`). Kullanıcı "sesim video için hızlı kalıyor" dedi; tek sesi tüm videoya yayma.
- **Reels (Instagram):** Aynı düzen ama buton "Tam analiz YouTube'da" ve **y=1500'de** (Instagram açıklaması alttaki ~400 px'i kapatıyor).
  **İlk kare siyah olmasın**, Instagram'da ilk 1 saniyede kaydırılıyor. Reels en fazla ~3 dk; uzun videodan özet çıkar.
  Altyazı şart. Bkz. `scripts/shorts_reels/reels_dikey.sh`.
- Instagram hesabı: @besiktastrnsfer (Beşiktaş transfer haberleri, "yaz transferinde ilk biz verdik"). X: @seferzz495.

## 7. Çalışma tarzı
- Tam render'dan önce en kalabalık anlardan birkaç kare alıp kontrol et (`ffmpeg -ss T -i video -frames:v 1 kare.jpg`).
- Bitince kısa söyle: ne çıktı, dosya nerede, eksik bir şey varsa ne. Adım adım anlatma.
- Kanal yeni (~20 abone). Analiz ve öneri verirken gerçekçi ol, abartma.

## 8. Veri çekme (internetten, ücretsiz)
- **Ana kaynak: API-Football (api-sports.io), ücretsiz plan.** Günde 100 istek; tüm ligler ve uç noktalar açık
  (fikstür, puan durumu, kadrolar, oyuncu istatistikleri, maç istatistikleri, transferler). Kayıt ücretsiz, kart istemez.
  İstemci: `scripts/veri/api_football.py`. Anahtar `.env` dosyasında (`API_FOOTBALL_KEY=`); bu dosyayı ASLA paylaşma/yükleme.
  - Günlük 100 isteği koru: her şey `veri_cache/`e yazılır, biten maçların verisi bir daha çekilmez.
  - Lig/takım ID'lerini ilk kullanımda arama uç noktasıyla doğrula.
- **FBref artık xG gibi gelişmiş istatistik vermiyor** (Ocak 2026'da kaldırıldı); sadece temel sayılar için kullan.
- Piyasa değeri/sözleşme: Transfermarkt sayfasını oku, ama sayıların tarihini videoda belirt ("Haziran 2026 itibarıyla").
- Kendi hesapladığın her istatistiği (90 dk başına, isabet oranı) koddan hesapla, kafadan yazma; kaynağı ve tarihi ekranda göster.
- **Transfer haberleri:** Sadece 2. bölümdeki 6 gazeteci. Haberi bulduğunda hangi gazeteci, ne zaman, ne dedi — Sefer'e
  kaynak linkiyle göster; onaylamadan videoya "haber" diye koyma.

## 9. Ses klonu (sadece Sefer'in kendi sesi)
- Model: **Chatterbox Multilingual** (Resemble AI, MIT lisansı, Türkçe destekli, 5-10 sn referansla klonlar).
  Betik: `scripts/ses/ses_klonu.py`. Referans: `ses_ornek/referans.wav` (Sefer'in temiz, tek kişilik kaydı).
- Ne için: eksik kalan kısa cümleler, telaffuz düzeltmesi, bölüm geçiş cümleleri, ileride dublaj.
  **Ana yorumlar her zaman Sefer'in gerçek kaydı olur.** Klon dosyalarını Sefer dinleyip onaylamadan videoya koyma.
- Asla başka birinin sesini klonlama (gazeteci, oyuncu, teknik direktör, yorumcu).
- YouTube kişinin kendi sesini klonlamasını "AI içerik" beyanı gerektirmeyenler arasında sayıyor; ama videonun gerçekte
  olmamış bir olayı gerçekmiş gibi gösterecek bir sahnesi olursa yüklemede "Altered content: Yes" seç.
- Model çıktılarına görünmez filigran (watermark) ekler; bu normal, kaldırmaya çalışma.

## 10. Görseller
- Önce serbest lisanslılar: `scripts/gorsel/commons_indir.py "Oyuncu Adı"` (Wikimedia Commons, lisans bilgisi .txt olarak gelir).
- Kulüp armaları ve ajans fotoğrafları (Getty, AA, Reuters vb.) telifli olabilir; kullanmadan önce Sefer'e sor, kaynağı açıklamaya yaz.
- Gerçek kişilerin yapay zekayla üretilmiş sahte fotoğraflarını yapma.

## 11. Konsept üretme ve video akışı
Sefer bir fikir verdiğinde ya da "yeni konsept bul" dediğinde:
1. **Gündemi tara:** Beşiktaş'ın son/sıradaki maçı, puan durumu, sakatlıklar, 6 gazetecinin transfer haberleri (web araması + API).
2. **3-5 konsept öner**, her biri için: başlık, neden şimdi izlenir, hangi veriyle desteklenir, tahmini süre, Shorts çıkar mı.
   Var olan seriler: "Gündemdeki Oyuncu", maç önü analiz, derbi sonrası analiz. Yeni seri önerebilirsin.
3. Sefer seçince: **konuşma metni** yaz (Sefer'in ağzından, samimi, kısa cümleler) → Sefer okuyup kaydeder.
4. Sahneleri `gh.py` kalıbıyla çiz, sesleri yerleştir, altyazı bas, Shorts/Reels çıkar, kapak + açıklama + etiket hazırla.
5. **Her aşamada Sefer onaylar:** konsept → metin → ilk kurgu → final. Hiçbir şeyi Sefer'in hesaplarına kendin yükleme.
