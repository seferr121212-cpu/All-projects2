# 1900'den Günümüze: Şehir Devletleri (Godot 4.7)

Fazlar 1–5 oynanabilir prototip (görsel cila henüz yapılmadı).

- Çalıştır: Godot 4.7 ile `godot-1900/project.godot` dosyasını aç, F5.
- **Kamera:** WASD / ok tuşları, fare tekerleği zoom. **Zaman:** `Boşluk` duraklat, 1x/2x/4x.
- **Şehir:** sol tık seç (bilgi, inşaat, asker eğitimi). `Esc` seçimi/panelleri kapatır.
- **Ordu:** kendi şehrini seç → sağ tık ile hedef şehre gönder (`Shift` = yarısı). Düşmana saldırmak için önce savaş ilan et.
- **T** Teknoloji ağacı • **F** Diplomasi (savaş/barış, ittifak, ticaret, casusluk, zafer durumu). Üst barda vergi oranı.
- **Zafer:** Askeri (10 şehir), Ekonomik (12.000 altın + 3 ticaret rotası), Bilimsel (Füzyon Projesi), Diplomatik (5 müttefik). 2026'ya kadar kazanamazsan oyun biter.
- Veri: `data/*.json` (ideolojiler, teknolojiler, binalar, birimler, tarihsel olaylar).
- Autoload'lar: GameManager, EconomyManager, TechManager, EventManager, DiplomacyManager, MilitaryManager, AIController, VictoryManager.

## Görseller (gerçekçi arazi ve sprite'lar)

- **Arazi:** `scenes/main/Terrain.gd` + `Terrain.gdshader` — gürültüden üretilen yükseklik/nem haritası, fotoğraf dokulu biyomlar, animasyonlu su, ağaç/kaya dağılımı.
- **Eski Godot pişiricisi:** `tools/Bake.tscn` yalnızca yedek arazinin ağaç/kaya sprite'ları içindir (şehir ve birimler artık Blender'dan gelir; bunu çalıştırmak Blender sprite'larının üzerine yazar):
  `xvfb-run -a godot --path . --rendering-driver opengl3 res://tools/Bake.tscn`
- **Lisans:** `assets/textures` dokuları [Poly Haven](https://polyhaven.com) kaynaklıdır, CC0. Büyük 3D modeller (`assets/models/`) depoya dahil değildir.

## Ses ve içerik
- `autoloads/AudioManager.gd`: ses dosyası kullanmadan kodla üretilen efektler ve çağa göre değişen döngüsel müzik. **M** tuşu sesi kapatır/açar.
- Yeni birimler: Topçu, Mekanize Piyade, Füze Bataryası. Yeni binalar: Liman, Banka, Hastane, Silah Fabrikası. Yeni teknoloji: Topçu Birlikleri.
- Denge: barış süresi 12 yıl, büyük devletlerin saldırganlığı üstel olarak azalır, 4+ şehirli devlete karşı koalisyon eşiği düşer.

## Blender ile üretilen görseller

Harita, şehirler, birimler ve ikonlar Blender (Cycles) ile render edilir; oyun yalnızca PNG/JPG'leri kullanır.
Blender'ın Python modülü (`pip install bpy`, Python 3.13) yeterlidir:

```bash
python tools/blender/make_map.py <proje_kökü> 1.0 20        # assets/map/*.jpg + data/map.json  (~7 dk, 4 çekirdek)
python tools/blender/make_sprites.py <proje_kökü> all 48    # assets/sprites, assets/icons + data/sprites.json
```

- **Harita:** sabit, el yapımı görünümlü kıta: dağlar, nehirler, göller, ~10 bin ağaçlık ormanlar, şehir çevresinde tarlalar ve şehirleri bağlayan toprak yollar. Şehir konumları `data/map.json`'dan gelir, her oyunda devletlere karışık dağıtılır. Dosya yoksa eski gürültü tabanlı shader arazi kullanılır.
- **Şehirler:** 4 çağ × 3 büyüklük; tuğla evler, kilise, belediye, fabrikalar → beton apartmanlar, soğutma kuleleri → cam gökdelenler, güneş panelleri, rüzgâr türbinleri. Gölgeler haritaya düşer (shadow catcher).
- **Birimler ve ikonlar:** 8 birim, 15 bina ve 5 kaynak ikonu; şehir panelindeki inşaat/eğitim düğmelerinde ve üst çubukta kullanılır.
