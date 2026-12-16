extends PanelContainer
## Adım adım öğretici: sol üstte bir kart. Her adım ya "İleri" ile ya da oyuncu istenen
## şeyi yapınca kendiliğinden geçer; ilgili alt çubuk düğmesi parlar. Her an atlanabilir.

signal finished

const STEPS: Array[Dictionary] = [
	{ "title": "Yüzyılın Devletleri'ne hoş geldin", "icon": "n_globe",
		"text": "1900'desin. 10 şehir devletinden biri seninki (★). 2026'ya kadar dört yoldan birinden kazan: askeri, ekonomik, bilimsel ya da diplomatik.\n\nKamera: WASD / ok tuşları, fare tekerleği yakınlaştırır. Zaman: Boşluk duraklatır, 1x/2x/4x hızlandırır. Oyun şu an duraklatıldı.",
		"check": "" },
	{ "title": "Başkentini seç", "icon": "b_market",
		"text": "Haritada ★ işaretli şehrine sol tıkla. Sağda şehir paneli açılır: nüfus, savunma, aylık üretim ve binalar.",
		"check": "city" },
	{ "title": "Bir bina kur", "icon": "b_farm",
		"text": "Şehir panelinin İnşa sekmesinden bir bina seç. Tarla gıda ve nüfus, Fabrika sanayi, Pazar altın, Üniversite bilim verir. Kışla olmadan asker eğitemezsin.",
		"check": "build" },
	{ "title": "Bütçeye göz at", "icon": "r_gold", "highlight": "economy",
		"text": "Alttaki Ekonomi düğmesine (E) bas. Gelir ve gider kalemlerini, vergiyi, piyasayı, ekonomi politikasını ve krediyi buradan yönetirsin.",
		"check": "panel:economy" },
	{ "title": "Bir teknoloji araştır", "icon": "r_science", "highlight": "tech",
		"text": "Teknoloji paneli (T): bilim stoğun yeterse \"Araştır\", yetmezse \"Kuyruğa ekle\" de; bilim biriktikçe sırayla araştırılır. Demiryolları ticaret rotalarını açar.",
		"check": "tech" },
	{ "title": "Asker eğit", "icon": "unit_infantry",
		"text": "Kışlan olunca şehir panelinin Ordu sekmesinden birlik eğit. Her birlik aylık altın bakımı ister; barışta fazlasını \"Terhis\" ile sivil hayata döndürebilirsin.",
		"check": "train" },
	{ "title": "Ordu & Donanma", "icon": "ship_frigate", "highlight": "military",
		"text": "K panelinde seferberlik düzeyi, savaş yorgunluğu ve donanma var. Donanma için kıyı şehrinde Liman kur; filo abluka, ticaret akını ve çıkarma yapabilir.\n\nOrdu göndermek: kendi şehrini seç, hedef şehre sağ tıkla (Shift = yarısı).",
		"check": "panel:military" },
	{ "title": "Sınırlarını koru", "icon": "f_bunker", "highlight": "border",
		"text": "Sınırlar paneli (B): her komşu için gerginlik, istihbarat ve tehdit. Sınıra birlik gönder, duruş seç, karakol/siper/bunker kur. İstihbaratın yoksa baskınları göremezsin.",
		"check": "panel:border" },
	{ "title": "Diplomasi", "icon": "n_globe", "highlight": "diplomacy",
		"text": "Diplomasi (F): ilişkiler, ittifak, ticaret rotası, savaş/barış ve casusluk. Zafer sekmesinde dört zafer yolunda ne kadar ilerlediğini görürsün.",
		"check": "panel:diplomacy" },
	{ "title": "Hazırsın", "icon": "r_manpower",
		"text": "F5 hızlı kayıt, F9 yükleme; oyun her Ocak'ta kendiliğinden kaydedilir. Olaylar zaman zaman karar ister.\n\nBoşluk tuşuyla zamanı başlat. Kolay gelsin!",
		"check": "" },
]

var hud: Node
var step: int = 0
var _title: Label
var _text: Label
var _icon: TextureRect
var _progress: Label
var _next: Button
var _done_label: Label
var _pulse: Tween
var _pulsing: Control
var _timer: float = 0.0
var _start_counts: Dictionary = {}


func _ready() -> void:
	set_anchors_preset(Control.PRESET_TOP_LEFT)
	position = Vector2(12, 64)
	custom_minimum_size = Vector2(390, 0)
	add_theme_stylebox_override("panel", UITheme.box(Color(0.06, 0.08, 0.12, 0.96), 10, UITheme.GOLD, 2, 14, 12))
	var v: VBoxContainer = VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	add_child(v)
	var h: HBoxContainer = HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	v.add_child(h)
	_icon = UIKit.icon(h, "", 44)
	var tv: VBoxContainer = VBoxContainer.new()
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.add_theme_constant_override("separation", 0)
	h.add_child(tv)
	_progress = UIKit.label(tv, "", 11, UIKit.DIM)
	_title = UIKit.label(tv, "", 18, UITheme.GOLD)
	_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text = UIKit.label(v, "", 14, UITheme.TEXT, true)
	_text.custom_minimum_size.x = 360
	_done_label = UIKit.label(v, "", 13, UIKit.WARN)
	var bh: HBoxContainer = HBoxContainer.new()
	bh.add_theme_constant_override("separation", 6)
	v.add_child(bh)
	var skip: Button = UIKit.button(bh, "Öğreticiyi kapat", func() -> String:
		_finish()
		return "")
	skip.flat = true
	var sp: Control = Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bh.add_child(sp)
	_next = UIKit.button(bh, "İleri ›", func() -> String:
		_advance()
		return "")
	_count_baseline()
	_show()


func _count_baseline() -> void:
	var p: int = GameManager.PLAYER_ID
	var b: int = 0
	for cid: int in EconomyManager.cities_of(p):
		b += EconomyManager.building_count(EconomyManager.cities[cid])
	_start_counts = { "buildings": b, "tech": TechManager.researched_count(p),
		"units": MilitaryManager.units_count(MilitaryManager.total_units(p)) }


func _show() -> void:
	var s: Dictionary = STEPS[step]
	_progress.text = "ÖĞRETİCİ  •  %d / %d" % [step + 1, STEPS.size()]
	_title.text = s["title"]
	_text.text = s["text"]
	_icon.texture = Art.icon(String(s.get("icon", "")))
	var check: String = s["check"]
	_next.text = "Bitir ✓" if step == STEPS.size() - 1 else ("İleri ›" if check == "" else "Bu adımı atla ›")
	_done_label.text = "" if check == "" else "▶ Yapınca kendiliğinden devam eder."
	_highlight(String(s.get("highlight", "")))
	size = Vector2.ZERO
	(func() -> void: size = Vector2.ZERO).call_deferred()   # metin kaydırma hesaplandıktan sonra küçült


func _advance() -> void:
	if step >= STEPS.size() - 1:
		_finish()
		return
	step += 1
	_show()


func _finish() -> void:
	_highlight("")
	visible = false
	finished.emit()
	queue_free()


func _highlight(key: String) -> void:
	if _pulse:
		_pulse.kill()
	if is_instance_valid(_pulsing):
		_pulsing.modulate = Color.WHITE
	_pulsing = null
	if key == "" or not hud or not hud.dock_buttons.has(key):
		return
	_pulsing = hud.dock_buttons[key]
	_pulse = create_tween().set_loops()
	_pulse.tween_property(_pulsing, "modulate", Color(1.6, 1.35, 0.6), 0.45)
	_pulse.tween_property(_pulsing, "modulate", Color.WHITE, 0.45)


func _process(delta: float) -> void:
	_timer += delta
	if _timer < 0.25:
		return
	_timer = 0.0
	var check: String = STEPS[step]["check"]
	if check != "" and _met(check):
		_advance()


func _met(check: String) -> bool:
	var p: int = GameManager.PLAYER_ID
	if check.begins_with("panel:"):
		return hud._panels[check.substr(6)].visible
	match check:
		"city":
			return hud._shown_city != null and EconomyManager.cities[hud._shown_city.city_id]["owner"] == p
		"build":
			for cid: int in EconomyManager.cities_of(p):
				if not EconomyManager.cities[cid]["queue"].is_empty():
					return true
			var b: int = 0
			for cid: int in EconomyManager.cities_of(p):
				b += EconomyManager.building_count(EconomyManager.cities[cid])
			return b > int(_start_counts["buildings"])
		"tech":
			return not TechManager.queue.is_empty() or TechManager.researched_count(p) > int(_start_counts["tech"])
		"train":
			for cid: int in EconomyManager.cities_of(p):
				if not EconomyManager.cities[cid]["train_queue"].is_empty():
					return true
			return MilitaryManager.units_count(MilitaryManager.total_units(p)) > int(_start_counts["units"])
	return false
