# Yüzyılın Devletleri (Godot 4.7)

1900'den 2026'ya, 10 şehir devletinin büyük strateji oyunu (eski adı: "1900'den Günümüze: Şehir Devletleri").

Fazlar 1–5 oynanabilir prototip; Blender görselleri, iller, sınır güvenliği, donanma, ekonomi ve yeni arayüz eklendi.

- Çalıştır: Godot 4.7 ile `godot-1900/project.godot` dosyasını aç, F5.
- **Kamera:** WASD / ok tuşları, fare tekerleği zoom. **Zaman:** `Boşluk` duraklat, 1x/2x/4x.
- **Şehir:** sol tık seç (bilgi, inşaat, asker eğitimi). `Esc` seçimi/panelleri kapatır.
- **Ordu:** kendi şehrini seç → sağ tık ile hedef şehre gönder (`Shift` = yarısı). Düşmana saldırmak için önce savaş ilan et.
- **İl:** haritada boş bir yere sol tık → il paneli (arazi, komşular, istihbarat, tahkimat inşası).
- **Alt komuta çubuğu:** **E** Ekonomi • **T** Teknoloji • **K** Ordu & Donanma • **H** Hava Kuvvetleri • **B** Sınır güvenliği • **F** Diplomasi • **I** İstatistik. Paneller paragraf yerine kart, ikon, çubuk ve istatistik kutularıyla kurulur (`scripts/UIKit.gd`, `scenes/ui/BasePanel.gd`).
- **Öğretici:** açılış ekranındaki "Öğreticiyi göster" kutusu (ilk oyunda açık). 10 adım; çoğu adım istenen şey yapılınca kendiliğinden geçer, ilgili alt çubuk düğmesi parlar (`scenes/ui/Tutorial.gd`).
- **Kayıt:** **F5** hızlı kayıt, **F9** hızlı yükleme (ikisi de **Esc** menüsünde); her Ocak'ta otomatik kayıt (Ayarlar'dan kapatılabilir). Açılış ekranında "devam et" düğmeleri (`scripts/SaveGame.gd`).
- **Zafer:** Askeri (10 şehir), Ekonomik (12.000 altın + 3 ticaret rotası), Bilimsel (Füzyon Projesi), Diplomatik (5 müttefik). 2026'ya kadar kazanamazsan oyun biter.
- Veri: `data/*.json` (ideolojiler, teknolojiler, binalar, birimler, tarihsel olaylar).
- Autoload'lar: GameManager, EconomyManager, TechManager, EventManager, DiplomacyManager, MilitaryManager, BorderManager, NavalManager, FinanceManager, AIController, VictoryManager, AudioManager.

## Görseller (gerçekçi arazi ve sprite'lar)

- **Arazi:** `scenes/main/Terrain.gd` + `Terrain.gdshader` — gürültüden üretilen yükseklik/nem haritası, fotoğraf dokulu biyomlar, animasyonlu su, ağaç/kaya dağılımı.
- **Eski Godot pişiricisi:** `tools/Bake.tscn` yalnızca yedek arazinin ağaç/kaya sprite'ları içindir (şehir ve birimler artık Blender'dan gelir; bunu çalıştırmak Blender sprite'larının üzerine yazar):
  `xvfb-run -a godot --path . --rendering-driver opengl3 res://tools/Bake.tscn`
- **Dünya haritası (canlı katmanlar):**
  - **Şehir dokusu** (`scenes/entities/City.gd`): her şehrin şehir planı haritada minyatür olarak çizilir (yollar, arsalar, ev, apartman, fabrika, gökdelen, santral, havalimanı…). Plan büyüdükçe, binalar seviye atladıkça ve çağ değiştikçe şehir haritada da büyür: 1900'ün kasabaları 1960'larda gökdelenli metropollere dönüşür.
  - **Şehirler arası ulaşım** (`scenes/main/WorldRoads.gd`): il merkezleri üzerinden en ucuz rotalar (dağlar pahalı). Görünüm çağa göre değişir: toprak yol → asfalt → refüjlü otoyol. Ana hatlara demiryolu eşlik eder. Yollarda atlı arabalar, sonra otomobil ve kamyonlar; raylarda trenler (1900'de buharlı, dumanlı) hareket eder.
  - **Su** (`MapWater.gdshader`): Blender döşemelerindeki deniz ve nehirlerde dalga ışığı, güneş parıltısı ve kıyıya vuran köpük bantları. Uzaktan bakınca karıncalanmasın diye söner.
  - **Mevsimler** (aynı shader, oyun tarihine göre sürekli): kışın kuzeyden ve dağlardan yayılan kar örtüsü (ormanlarda koyu benekler kalır) ve kuzey kıyılarında buz; ilkbaharda canlı yeşil; yazın sararan çayırlar; sonbaharda sarı-turuncu-kızıl ormanlar. Üst çubuktaki tarihin yanında mevsim simgesi (❄ 🌱 ☀ 🍂) görünür.
  - **Ülke renkleri ve sınırlar** (`BorderOverlay.gd`): uluslararası sınırdan ülke içine doğru sönen renk kuşağı (savaştaki sınırlarda kızıla çalar), il sınırları kesik çizgi.
  - **Canlı dünya** (`scenes/main/WorldLife.gd`): ticaret anlaşması olan limanlar arasında kıyı boyunca giden gemiler (1900 buharlı ve yelkenli, sonra kargo, modern çağda konteyner gemileri), limanların önünde balıkçı tekneleri, fabrika/santral bacalarından tüten duman (1900'de kara, sonra açık gri), yakın bakışta kuş sürüleri, 1925'ten sonra pervaneli uçaklar, 1955'ten sonra yoğuşma izi bırakan jetler (havalimanı olan şehirler arasında).
  - **Gece-gündüz** (`WorldMap.gd` + `NightLights.gd`): 90 saniyelik gün döngüsü (oyun duraklayınca durur); gün batımında turuncu, gece lacivert ışık. Geceleri şehirler binalarından parlar (gaz lambası sarısından modern LED beyazına), asfalt çağından itibaren yol lambaları, gemi fenerleri ve uçakların yanıp sönen seyir ışıkları yanar. Işıklar ayrı bir CanvasLayer'da toplamalı karışımla çizildiği için karanlıktan etkilenmez. Üst çubuktaki 🌓 düğmesi veya **N** tuşu döngüyü açar/kapatır.
  - **Bulutlar** (`Clouds.gdshader`): yakında yalnız sürüklenen bulut gölgeleri görünür, uzaklaştıkça bulutlar belirir.
- **Lisans:** `assets/textures` dokuları [Poly Haven](https://polyhaven.com) kaynaklıdır, CC0. Büyük 3D modeller (`assets/models/`) depoya dahil değildir.

## İller ve sınır güvenliği (`autoloads/BorderManager.gd`)

Harita 8000×4800 birim ve ~100 ile bölünmüştür (`data/map.json`, `assets/map/provinces.png`). Her il bir şehre bağlıdır; şehri alan, illerini de alır. Sınırlar haritada devlet renginde çift çizgiyle, savaştaki sınırlar kırmızı çizilir (`scenes/main/BorderOverlay.gd`).

- **Tahkimat (il bazında, 7 tür):** Karakol (istihbarat), Siper & Tel (savunma + yavaşlatma), Mayın Tarlası (geçen kara birliklerini yıpratır, İçten Yanmalı Motor), Bunker (asker olmasa da direnir), Hava Savunma (uçak/füze/İHA gücünü düşürür, Havacılık), Radar (komşu illeri görür, Elektronik), Elektronik Gözetim (baskını imkânsız kılar, İnternet). Seviyeli, kaynak ve süre ister.
- **Sınır orduları:** her komşu için ayrı birlik; duruş **Pasif / Savunma / Alarm** (masraf, savunma çarpanı, gerginlik etkisi farklı); zamanla artan **mevzilenme** (siper ve bunker tavanı yükseltir); aylık altın bakımı, ödenmezse mevzilenme düşer.
- **İstihbarat:** kapsama yoksa düşman tehdidi yalnızca kaba tahmin olarak görünür, ordu sınırı geçtiğinde uyarı gelmez ve savunma %25 zayıflar.
- **Sınır muharebesi:** savaştaki düşman ordusu sınır iline girdiği anda cephe ordusu + tahkimat + arazi (orman, dağ, nehir saldıranı zayıflatır) ile karşılaşır; kazanırsa sınırı yarar ve tahkimata hasar verir, kaybederse geri çekilir.
- **Gerginlik ve olaylar:** ilişkiler ve sınır yığınağına göre değişir; kaçakçılık, sınır çatışması, mülteci akını, yakalanan casus.
- Yapay zekâ da sınır ordusu kurar, duruş değiştirir ve tehdit altındaki sınırları tahkim eder.

## Ordu ve donanma (`MilitaryManager.gd`, `NavalManager.gd`, panel **K**)

- **Seferberlik:** Barış düzeni / Kısmi / Genel (Genel: savaşta ve Zorunlu Askerlik ile). İşgücü ve sanayi artar; altın, gıda ve istikrar düşer.
- **Terhis (sivilleştirme):** şehir panelinin Ordu sekmesinde her birlik türü için "Terhis" — işgücünün %70'i ve nüfus geri döner, bakım düşer.
- **Bakım ve yorgunluk:** her birlik ve gemi aylık altın bakımı ister. Kayıplar ve uzun savaşlar **savaş yorgunluğunu** artırır; yorgun taraf istikrar kaybeder ve barışa yanaşır (yapay zekâ oyuncuya da barış teklif eder).
- **Donanma:** kıyı şehrinde **Liman** gerekir. 6 gemi: Kruvazör, Dretnot Zırhlısı, Muhrip, Denizaltı, Uçak Gemisi, Füzeli Kruvazör (teknolojiyle açılır). Görevler: Limanda (kıyı savunması), Ticaret Koruma, Abluka, Ticaret Akını, Çıkarma Desteği. Filolar haritada limanlarında/hedef açığında görünür.
- **Deniz ticareti:** iki tarafın da limanı varsa ticaret rotası deniz yolu olur (gelir ×1.4, Konteynerleşme ile daha fazla); abluka altında ×0.3, akınlar altın çalar.
- **Çıkarma:** deniz hâkimiyeti + Çıkarma Desteği görevi varken ordular denizden düşman kıyı şehrine gider (denizde nakliye gemisi olarak görünür); çıkarma saldırısı ×0.85 (uçak gemisiyle ×1.0).
- Oyuncu her zaman kıyı şehrinden başlar.

## Ekonomi (`FinanceManager.gd`, panel **E**)

- **Bütçe:** gelir kalemleri (vergi, pazar/üretim, ticaret rotaları, silah ihracatı) ve giderler (ordu, donanma, sınır birlikleri, faiz) çubuklarla; net bütçe ve vergi oranı.
- **Piyasa:** gıda, sanayi ve bilim alınıp satılır; her işlem fiyatı oynatır, fiyatlar zamanla tabana döner.
- **Ekonomi politikası:** Karma, Serbest Piyasa, Devletçilik, Sosyal Devlet, Savaş Ekonomisi (yalnız savaşta); 12 ayda bir değiştirilebilir.
- **Kredi:** limit aylık brüt gelirin 20 katı, aylık %1.5 faiz (Merkez Bankacılığı yarıya indirir). Hazine eksiye düşerse acil kredi çekilir; kredi de yoksa **iflas**: birlikler firar eder, istikrar düşer.

## Teknoloji (panel **T**)

- Çağ sekmeleri, kategori filtresi (Ekonomi / Askeri / Deniz / Bilim), her teknolojide açtığı bina/birlik/gemi ikonları ve bilim çubuğu.
- **Araştırma kuyruğu:** en fazla 5 teknoloji; eksik gereksinimler otomatik eklenir, bilim yettikçe sırayla araştırılır (gelecek çağlar da kuyruğa alınabilir).
- Yeni teknolojiler: Dretnot, Zorunlu Askerlik, Denizaltı Harbi, Deniz Havacılığı, Merkez Bankacılığı, Lojistik, Güdümlü Füzeler, Konteynerleşme, Sonar, Uydular.

## Şehir planlama (`autoloads/CityPlanner.gd`, `scenes/city/CityView.gd`)
Kendi şehirlerinin her biri 48×48 karelik bir plan ızgarasıdır. Şehir panelindeki **Şehri Planla** düğmesi ya da şehre çift tıklama planlama ekranını açar (Esc / **← Dünya haritası** ile çıkılır; dünya zamanı akmaya devam eder).
- **Yollar**: sürükleyerek çizilir (kare başı 2 altın, küçük bakım). Her bina yola bitişik olmalı; 1900'de toprak, sonraki çağlarda asfalt yol.
- **Bölgeler**: Konut / Ticaret / Sanayi alanları sürükleyerek işaretlenir (yola en fazla 3 kare). Talep çubukları (RCI) olumluysa binalar kendiliğinden yükselir, arazi değeri + elektrik + su yeterliyse seviye atlar (ev → apartman → kule; 3. seviye Soğuk Savaş çağından sonra).
- **Hizmetler**: karakol, itfaiye, okul, hastane, park, üniversite — her birinin kapsama yarıçapı var; kapsanan konutlar daha mutlu ve değerli.
- **Altyapı**: kömür santrali (kirletir), su kulesi, nükleer santral, güneş çiftliği, liman (kıyıda). Elektrik veya su açığı mutluluğu ve istikrarı düşürür, binaları geriletir.
- **Üretim**: çiftlik, fabrika, banka, araştırma binaları da plana yerleştirilir ve ekonomideki normal etkilerini verir.
- Konut kapasitesi nüfus tavanıdır; ticaret altın, sanayi bölgesi sanayi üretir. Hizmet bakımı bütçede "Şehir hizmetleri" kalemidir.
- Bilgi katmanları: arazi değeri, kirlilik ve her hizmetin kapsaması. Ele geçirilen şehirler mevcut planlarıyla gelir.

### Ulaşım ve toplu taşıma
- **Trafik**: her bölge binası yolculuk üretir; yolculuklar yakın yollara dağılır ve her yol karesinin yükü kapasitesiyle karşılaştırılır. Sıkışık yollar arazi değerini, ticaret/sanayi verimini ve istikrarı düşürür. Yollarda trafik yoğunluğuna göre hareket eden arabalar (1900'de at arabaları da) görünür.
- **Bulvar** (İçten Yanmalı Motor): sokağı 2,3 kat kapasiteli geniş yola çevirir (kare başı 6 altın).
- **Tramvay / otobüs hattı**: duraklar + en az bir **Toplu Taşıma Deposu**; araçlar yollar üzerinden gider (1. Dünya Savaşı çağından sonra otobüs). Yolculukların ~%32'sini taşır.
- **Metro** (Seri Üretim): istasyonlar yer altından bağlanır, yollara yük bindirmez, ~%58 pay.
- **Banliyö treni** (Demiryolları): geniş kapsamalı garlar; sanayinin kamyon trafiğini de yarıya indirir.
- Hat aracıyla durakları sırayla tıkla, sağ tık / Enter ile hattı tamamla. Hat listesi sağdaki kartta (durum: çalışıyor / depo gerekli / yol bağlantısı yok), her hat silinebilir. Durak başına aylık bakım ödenir.
- **Vapur hattı** (kıyı şehirleri): denize uzanan iskeleler; vapurlar açık denizden (kıyıdan uzak) rota bulur, ~%38 pay.
- **Havalimanı** (Havacılık, şehir başına bir tane, 5×5): mutluluğa ve nüfusa bağlı turizm geliri, ticaret talebi artar; uçak gürültüsü çevresindeki konutların değerini düşürür. Pistte iniş-kalkış yapan uçaklar görünür.
- **Otoyol** (Lojistik, kare başı 16 altın): sokağın ~6 katı kapasite, yakındaki uzun yolculukları üstlenir. Binalara doğrudan erişim vermez, sokakla bağlanmalı. Harita kenarına ulaşan ve sokağa bağlı otoyol "bölgesel bağlantı" sağlar: ticaret ve sanayi üretimi +%10, sanayi talebi artar. 2 kare çevresindeki konutlarda gürültü (arazi değeri düşer). Otoyolda iki şeritli akan trafik ve kamyonlar görünür.
- **Otopark / Katlı otopark** (motorlu çağ): otoparksız ticaret binaları arazi değeri kaybeder ve park yeri arayan araçlar trafiği %30 artırır. Kapsama "Otopark" katmanında ve istatistik kartında görünür.
- Yol, bulvar ve otoyol "Yollar & Bölgeler" sekmesinde; ulaşım binaları ve otoparklar "Ulaşım" sekmesinde, hat araçları "Hatlar" sekmesinde. "Gürültü" katmanı otoyol gürültüsünü gösterir.
- Bilgi katmanları: **Trafik** (yeşil → kırmızı) ve **Toplu taşıma** (durak kapsaması, yolculukların taşınma payı).

### Yapay zekâ belediyesi (`scripts/CityAI.gd`)
- **Her şehrin** bir planı var. Yapay zekâ devletlerinin şehirlerini, oyuncunun kullandığı araçlarla ve aynı kurallarla bir belediye yönetir. Kararlar şehirler arasında sırayla, 3 ayda bir verilir.
- Öncelik sırası:
  1. Elektrik ve su açığını kapatma (kömür, güneş veya nükleer santral; su kulesi).
  2. Talep olan bölgeyi açma: konut merkeze ve sanayiden uzağa, sanayi kendi tarafına. Yer kalmadıysa ızgarayı en boş yöne bir blok genişletme.
  3. En zayıf hizmeti kapatma: bina, kapsamadığı en çok konutu görecek yere kurulur.
  4. Trafik: sıkışık sokakları bulvara çevirme. Büyük şehirde harita kenarına otoyol.
  5. Toplu taşıma: depo, yoğun bölgelere duraklar, sonra hat (Seri Üretim çağından sonra büyük şehirde metro).
  6. Otopark ve büyük, zengin şehirlerde havalimanı.
- Yapay zekâ her inşaatta kaynağın bir kısmını orduya ve araştırmaya yedek bırakır.
- **Yabancı şehirleri incele**: dünya haritasında şehre çift tıkla ya da şehir panelinde "🔍 Şehri İncele". Plan salt okunur açılır ve sağdaki kartta belediyenin son kararları görünür.
- **Otomatik belediye**: oyuncu şehrinde araç çubuğundaki "🤖 Otomatik belediye" düğmesi aynı yapay zekâyı senin şehrine bağlar. İstediğin an kapatıp elle devam edebilirsin.
- **Fetih**: fethedilen şehrin planı (yollar, binalar, hatlar) korunur ve yeni sahibine geçer.

## Arayüz
- **Esc menüsü** (`scenes/ui/PauseMenu.gd`): oyunu duraklatır; hızlı kayıt/yükleme, Ayarlar, Kısayollar (**F1**), ana menüye dönüş, çıkış.
- **Ayarlar** (`scripts/Settings.gd`, `user://settings.cfg`): müzik ve efekt sesi, tam ekran, arayüz boyutu (%85–130), gece-gündüz, bulutlar, kamera hızı, otomatik kayıt. Değişiklikler hemen uygulanır ve saklanır.
- **Mini harita** (sağ alt, `scenes/ui/Minimap.gd`): il sahipleri, şehirler (savaştakiler kırmızı halkalı), ordular ve kamera alanı. Tıkla ya da sürükle, kamera oraya gider; "–" ile küçültülür.
- **İstatistik ve sıralama** (**I**, `scenes/ui/StatsPanel.gd`): puan, nüfus, hazine, gelir, askeri güç, teknoloji ve şehir sayısına göre sıralama; her metrik için 3 ayda bir kaydedilen çizgi grafikleri.
- **Bildirim geçmişi** (**L**, `scenes/ui/LogPanel.gd`): tüm bildirimler tarihleriyle, türe göre filtrelenir; üst çubuktaki zil okunmamış sayısını gösterir.
- **Uyarılar** (sol üst, `scenes/ui/Alerts.gd`): yaklaşan düşman ordusu, savaş, abluka, bütçe/gıda açığı, düşük istikrar, elektrik/su yetersizliği, boşta kalan araştırma. Tıklayınca ilgili panel ya da şehir açılır.
- **Olay kartları** (`scenes/ui/EventPopup.gd`): tarihî olaylar ve karar bekleyen olaylar etkileri renkli etiketlerle, seçenekleri maliyetleriyle gösteren kartlarla gelir; kart açıkken oyun durur.
- **Açılış ekranı**: iki sütun; ideoloji kartları (Blender ikonları ve etki etiketleri), zorluk seçimi, öğretici kutusu ve kayıtlardan devam.
- Paneller ekranın ortasında açılır, alt çubuğun üstünde kalır; dışına tıklamak ya da Esc kapatır. Şehir paneli içeriği kadar uzar.

## Hava kuvvetleri (`autoloads/AirManager.gd`, panel **H**)
- **Hava sahası:** her şehrin çevresindeki iller bir hava sahasıdır. Üstünlük (%0–100) her ay sahadaki avcı gücü ve hava savunmasıyla hesaplanır.
- **Hava üssü:** Havacılık teknolojisiyle şehirde 1–3 seviye kurulur (seviye başına 24 uçak, 3 ay). Uçaklar üste 4'lü siparişlerle üretilir; aynı üsteki aynı tip uçaklar bir **hava grubu** olur. Gruplar başka üsse taşınabilir ya da hurdaya ayrılabilir.
- **Uçaklar** (`data/aircraft.json`, 9 tip): Çift Kanatlı Avcı, Pike Bombardıman, Torpido Uçağı, Ağır Bombardıman, Jet Avcı, Jet Bombardıman, Taarruz Helikopteri, Hayalet Avcı, Silahlı İHA. Her birinin hava/yer/bomba/deniz saldırısı, savunması ve menzili var.
- **Görevler:** Üste (kendi sahasını korur), Hava Üstünlüğü, Yakın Hava Desteği, Stratejik Bombardıman, Önleme, Deniz Saldırısı. Hedef saha menzil içinde olmalı.
- **Etkiler:** üstünlük kara savaşlarında ±%10, yakın destek +%30'a kadar (şehir ve sınır savaşları). Bombardıman sanayi, altın ve istikrarı düşürür, fabrika/santral yıkabilir. Deniz saldırısı limandaki ya da ablukadaki filoları batırır. Hava Savunma ve Radar tahkimatları, hava üssü ve Radar teknolojisi düşman uçaklarını düşürür; hayalet uçaklar az etkilenir. Deneyim çarpıştıkça artar (+%25'e kadar).
- **Yeni teknolojiler:** Stratejik Bombardıman, Radar, Jet Motoru, Helikopterler, Hayalet Teknolojisi.
- **Yapay zekâ:** başkente üs kurar, avcı/yakın destek/bombardıman dengeli üretir. Savaşta avcıları cepheye, bombalanan şehri varsa oraya önlemeye gönderir; bombardıman uçaklarıyla kalabalık ve savunmasız şehirleri vurur.
- **Harita:** şehir yanında Blender ile render edilmiş hava üssü ve park etmiş uçaklar; göreve giden kol uçuşları (gölgeli, jetlerde iz), it dalaşında izli mermiler, bombalanan şehirlerde patlama ve duman. Sol üstte "bombalanıyor" uyarısı.
- Eski "Savaş Uçağı" kara birliği artık eğitilmez; havacılık bu sistemden yürür (İHA kara birliği duruyor).

## İkmal (`autoloads/SupplyManager.gd`, Ordu paneli → İkmal, harita **Y**)
- Her il, sahibinin şehirlerinden (ikmal merkezleri) uzaklığa göre bir **ikmal değeri** alır. Menzil temel 1300 birimdir; Demiryolları, İçten Yanmalı Motor ve Lojistik teknolojileri uzatır.
- **Lojistik merkezi** (şehir paneli → Ordu, 1–3 seviye, 2 ay): şehrin ikmal gücünü artırır. 2. seviyeden sonrası Demiryolları ister. Başkent ve ablukasız liman ek güç verir; düşük istikrar düşürür.
- Arazi (orman, dağ), kış ayları ve düşman hava üstünlüğü (ikmal yolları bombalanır) ikmali azaltır. Düşman toprağında −%40; müttefik toprağında müttefikin ikmalinin %70'i kullanılır.
- Ordunun **ikmal oranı** = bulunduğu yerdeki ikmal / birliklerin ihtiyacı (tank ve mekanize 2 kat ister). %100'ün altında saldırı en fazla %50 düşer, %50'nin altında ordu her ay erir. Sınır birliklerinin savunması da cephe ikmaline bağlıdır.
- **İkmal haritası** (Y): kendi illerin kırmızı → yeşil renklenir, lojistik merkezleri işaretlenir, ordulara akan ikmal kolları ve ordu üstünde ikmal yüzdesi görünür.

## Komutanlar (`autoloads/GeneralManager.gd`, Ordu paneli → Komutanlar)
- Her devlet 2 tuğgeneralle başlar; şehir sayısına göre en fazla 8 komutan atanabilir.
- Yetenekler: Saldırı, Savunma, Lojistik, Planlama (1–6). Özellikler: Taarruzcu, Savunma Ustası, Lojistikçi, Dağ Savaşçısı, Zırh Komutanı, Hava-Kara Koordinasyonu, Siper Ustası, Pervasız, Kış Savaşçısı.
- **Görev:** Taarruz ordusu (gönderilen bir sonraki orduya komuta eder), bir sınır cephesi (savunma, ikmal, tahkim hızı) ya da yedek.
- Muharebeler deneyim verir; rütbe atlayınca (Tuğgeneral → Mareşal) yetenek ve yeni özellik gelir. Komutan savaşta ölebilir, 67 yaşında emekli olur.
- Portreler çağa göre üniforma ve şapka değiştirir (Blender, `assets/icons/g_<çağ>_<ten>.png`).

## Tümen şablonları ve birleşik silahlar (Ordu paneli → Tümenler)
- En fazla 6 şablon, şablon başına en fazla 12 birlik. Şablonlar şehir panelindeki "Tümen eğit" bölümünden tek seferde eğitilir.
- **Birleşik silah bonusu:** piyade + %15–50 topçu +%10, en az %25 tank + piyade/mekanize +%15, mekanize + topçu +%5, 4+ birlik türü +%5 (en fazla +%25). Garnizon, ordu ve sınır birliklerinin gücüne uygulanır.
- Yapay zekâ savaşta şablonlarını da eğitir.

## Semtler ve politikalar (şehir görünümü → Semtler)
- "Semt boya" aracıyla alan seç; en fazla 8 semt. Sağdaki listeden ad değiştir, sil, yeni semt aç.
- Politikalar semtteki bölge binalarına uygulanır (bina başına aylık altın): Geri dönüşüm, Ağır vasıta yasağı, Enerji tasarrufu, Su tasarrufu, Ücretsiz toplu taşıma, Yüksek yapı yasağı, Turizm teşviki, Yeşil sanayi (Elektronik), Duman dedektörü.
- "Semtler" katmanı semt sınırlarını, adlarını ve politika simgelerini gösterir.

## Çöp ve cenaze hizmetleri
- Her bölge binası ayda çöp, her konut cenaze üretir. Kapsama alanındaki binalardan kapasite oranında toplanır; kapsanmayan ya da kapasitesi yetmeyen binalarda birikir (arazi değeri, istikrar düşer; salgın riski artar). Haritada çöp torbaları ve sinekler görünür.
- **Çöp:** Depolama Alanı (dolar), Çöp Yakma Tesisi (Seri Üretim; dolmaz, elektrik üretir, kirletir), Geri Dönüşüm Merkezi (Elektronik; sanayi üretir).
- **Cenaze:** Mezarlık (dolar), Krematoryum (Buhar Gücü; dolmaz).
- Katmanlar: Çöp, Cenaze. Yeni şehirler bir depolama alanı ve mezarlıkla başlar; yapay zekâ belediyesi bu hizmetleri de kurar.

## Afetler
- **Yangın:** itfaiye kapsaması düşükse daha sık çıkar ve komşu binalara yayılır; kapsama içinde çoğunlukla büyümeden söner. Duman dedektörü politikası riski yarıya indirir.
- **Deprem** (nadir): binalar seviye kaybeder ya da yıkılır, nüfus ve istikrar düşer.
- **Sel:** kıyı şehirlerinde, ilkbaharda iki kat sık; kıyıya yakın binalar su altında kalır.
- **Salgın:** sağlık kapsaması düşük, cenaze ve çöp birikmişse çıkar; birkaç ay boyunca nüfus her ay %1 azalır, mutluluk düşer.
- **Endüstriyel kaza:** sanayi bölgesinde yangın ve kimyasal sızıntı (aylarca kirlilik). Yeşil sanayi riski azaltır.
- Yıkılan binaların yerinde birkaç ay **enkaz** kalır (buldozerle hemen temizlenir). **Afet Koordinasyon Merkezi** (Radyo) kapsama alanında yangın yayılmasını, deprem ve sel hasarını yarıya indirir, salgınları kısaltır. Son afetler Semtler panelinde listelenir.

## Windows sürümü (.exe)
- `export_presets.cfg` içinde "Windows Desktop" ön ayarı var (tek dosya, PCK gömülü, x86_64, OpenGL uyumluluk modu).
- Godot 4.7 dışa aktarma şablonu kuruluyken: `godot --headless --path . --export-release "Windows Desktop" ../build/YuzyilinDevletleri.exe`
- Kayıtlar ve ayarlar Windows'ta `%APPDATA%\Godot\app_userdata\Yüzyılın Devletleri\` altına yazılır.

## Uzun oynanış testi (1900–2026, başsız simülasyon)
- Bütün devletler 126 yıl boyunca otomatik oynatıldı. Bulunan ve düzeltilen sorunlar: depolama alanları birkaç yılda dolup şehirleri çöpe boğuyordu (kapasite artırıldı, belediye binasına küçük çöp/cenaze ekibi eklendi, yapay zekâ dolan tesisi kapatıp yenisini kuruyor), yoksul yapay zekâ temel hizmetleri hiç kuramıyordu (zorunlu altyapı için yedek şartı gevşetildi), salgınlar çok sıktı, mutluluk eksiye düşebiliyordu, komutanlar hiç terfi etmiyordu (savaşta aylık tecrübe), komutansız kalan devlet yeni komutan alamıyordu, yok olan devletin ordusu haritada kalıyordu.

## Ses ve içerik
- `autoloads/AudioManager.gd`: ses dosyası kullanmadan kodla üretilen efektler ve çağa göre değişen döngüsel müzik. **M** tuşu sesi kapatır/açar.
- Yeni birimler: Topçu, Mekanize Piyade, Füze Bataryası. Yeni binalar: Liman, Banka, Hastane, Silah Fabrikası. Yeni teknoloji: Topçu Birlikleri.
- Yapay zekâ: her devlet önce kışla kurar; tehdit altındaki devlet savunma birliği basar; bakım brüt gelirin barışta %40'ını, savaşta %70'ini aşınca eğitim durur, fazlası terhis edilir; başkentlerin ek surları var. İttifak ve barış teklifleri oyuncuya pencere olarak gelir (kendiliğinden kurulmaz).
- Denge: barış süresi 12 yıl, büyük devletlerin saldırganlığı üstel olarak azalır, 4+ şehirli devlete karşı koalisyon eşiği düşer.

## Blender ile üretilen görseller

Harita, şehirler, birimler ve ikonlar Blender (Cycles) ile render edilir; oyun yalnızca PNG/JPG'leri kullanır.
Blender'ın Python modülü (`pip install bpy`, Python 3.13) yeterlidir:

```bash
python tools/blender/make_map.py <proje_kökü> 1.0 20        # assets/map/world_*.jpg, provinces.png + data/map.json  (~30 dk, 4 çekirdek)
python tools/blender/make_sprites.py <proje_kökü> all 48    # assets/sprites, assets/icons + data/sprites.json (yalnız gemi/tahkimat/diğer ikonlar: extra; arayüz ikonları: ui; uçaklar ve hava üssü: air)
```

- **Harita:** sabit, el yapımı görünümlü kıta: dağlar, nehirler, göller, ~77 bin ağaçlık ormanlar, şehir çevresinde tarlalar ve şehirleri bağlayan toprak yollar. 2×2 döşeme + geniş arka plan olarak render edilir; il sınırları (bükülmüş Voronoi, ~100 il) aynı betikte üretilir. Şehir konumları `data/map.json`'dan gelir, her oyunda devletlere karışık dağıtılır. Dosya yoksa eski gürültü tabanlı shader arazi kullanılır.
- **Şehirler:** 4 çağ × 3 büyüklük; tuğla evler, kilise, belediye, fabrikalar → beton apartmanlar, soğutma kuleleri → cam gökdelenler, güneş panelleri, rüzgâr türbinleri. Gölgeler haritaya düşer (shadow catcher).
- **Birimler ve ikonlar:** 8 birim, 15 bina ve 5 kaynak ikonu; şehir panelindeki inşaat/eğitim düğmelerinde ve üst çubukta kullanılır.
