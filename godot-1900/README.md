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
- **Şehir/birim sprite'ları:** `assets/sprites/` altındaki izometrik PNG'ler `tools/Bake.tscn` ile (3D → 2:1 izometrik) önceden üretilir:
  `xvfb-run -a godot --path . --rendering-driver opengl3 res://tools/Bake.tscn`
- **Lisans:** `assets/textures` dokuları [Poly Haven](https://polyhaven.com) kaynaklıdır, CC0. Büyük 3D modeller (`assets/models/`) depoya dahil değildir.

## Ses ve içerik
- `autoloads/AudioManager.gd`: ses dosyası kullanmadan kodla üretilen efektler ve çağa göre değişen döngüsel müzik. **M** tuşu sesi kapatır/açar.
- Yeni birimler: Topçu, Mekanize Piyade, Füze Bataryası. Yeni binalar: Liman, Banka, Hastane, Silah Fabrikası. Yeni teknoloji: Topçu Birlikleri.
- Denge: barış süresi 12 yıl, büyük devletlerin saldırganlığı üstel olarak azalır, 4+ şehirli devlete karşı koalisyon eşiği düşer.
