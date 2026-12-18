extends Control
## Esc menüsü: devam, kayıt, ayarlar (ses, ekran, arayüz ölçeği, harita efektleri), kısayollar,
## ana menüye dönüş ve çıkış. Açıkken oyun durur; kapanınca önceki duruma döner.

const SETUP_SCENE: String = "res://scenes/ui/SetupScreen.tscn"
const KEYS: Array = [
	["Boşluk", "Duraklat / devam"], ["1x 2x 4x", "Oyun hızı (üst çubuk)"], ["WASD / oklar", "Kamerayı kaydır"],
	["Tekerlek", "Yakınlaş / uzaklaş"], ["Sol tık", "Şehir / il seç"], ["Çift tık", "Şehri planla"],
	["Sağ tık", "Seçili şehrin ordusunu gönder (Shift: yarısı)"], ["E", "Ekonomi"], ["T", "Teknoloji"],
	["K", "Ordu & Donanma"], ["H", "Hava Kuvvetleri"], ["Y", "İkmal haritası"], ["B", "Sınır güvenliği"], ["F", "Diplomasi"], ["I", "İstatistik ve sıralama"],
	["L", "Bildirim geçmişi"], ["N", "Gece-gündüz döngüsü"], ["M", "Sesi kapat / aç"],
	["F5 / F9", "Hızlı kayıt / yükle"], ["F1", "Bu liste"], ["Esc", "Pencereyi kapat / bu menü"],
]

var hud: Node
var _card: VBoxContainer
var _was_paused: bool = false


func _ready() -> void:
	visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var dim: ColorRect = ColorRect.new()
	dim.color = Color(0.02, 0.03, 0.05, 0.62)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var pc: PanelContainer = PanelContainer.new()
	var st: StyleBoxFlat = UITheme.box(Color(0.07, 0.09, 0.13, 0.98), 14, Color("3a4c6a"), 1, 26, 22)
	st.border_width_top = 3
	st.border_color = UITheme.GOLD.darkened(0.2)
	st.shadow_color = Color(0, 0, 0, 0.55)
	st.shadow_size = 24
	pc.add_theme_stylebox_override("panel", st)
	pc.custom_minimum_size = Vector2(440, 0)
	center.add_child(pc)
	_card = VBoxContainer.new()
	_card.add_theme_constant_override("separation", 8)
	pc.add_child(_card)


func open(page: String = "main") -> void:
	if not visible:
		_was_paused = GameManager.paused
		GameManager.set_paused(true)
	visible = true
	_show(page)


func close() -> void:
	visible = false
	GameManager.set_paused(_was_paused)


func _show(page: String) -> void:
	UIKit.clear(_card)
	match page:
		"settings": _settings_page()
		"keys": _keys_page()
		_: _main_page()


func _title(text: String, sub: String, icon_name: String) -> void:
	var h: HBoxContainer = HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	_card.add_child(h)
	UIKit.icon(h, icon_name, 52)
	var v: VBoxContainer = VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	h.add_child(v)
	UIKit.label(v, text, 26, UITheme.GOLD)
	UIKit.label(v, sub, 13, UITheme.TEXT_DIM)
	_card.add_child(HSeparator.new())


func _big(text: String, action: Callable, primary: bool = false) -> Button:
	var b: Button = Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 44)
	b.add_theme_font_size_override("font_size", 17)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	if primary:
		b.add_theme_stylebox_override("normal", UITheme.box(Color("2563eb"), 9, Color("60a5fa"), 1, 16, 8))
		b.add_theme_stylebox_override("hover", UITheme.box(Color("3b82f6"), 9, Color("93c5fd"), 1, 16, 8))
	else:
		b.add_theme_stylebox_override("normal", UITheme.box(Color("172030"), 9, Color("2c3a50"), 1, 16, 8))
		b.add_theme_stylebox_override("hover", UITheme.box(Color("223049"), 9, UITheme.ACCENT, 1, 16, 8))
	b.pressed.connect(action)
	_card.add_child(b)
	return b


func _main_page() -> void:
	_title("Duraklatıldı", "%s  •  %s" % [GameManager.get_date_string(), TechManager.get_era_name()], "u_settings")
	_big("▶   Oyuna devam et", close, true)
	_big("💾   Hızlı kayıt  (F5)", func() -> void:
		if hud:
			hud._quick_save())
	var load_btn: Button = _big("📂   Hızlı kaydı yükle  (F9)", func() -> void:
		close()
		if hud:
			hud._quick_load())
	load_btn.disabled = not SaveGame.exists("quick")
	_big("⚙   Ayarlar", func() -> void: _show("settings"))
	_big("⌨   Kısayollar", func() -> void: _show("keys"))
	_card.add_child(HSeparator.new())
	_big("🏠   Ana menüye dön", func() -> void:
		GameManager.set_paused(false)
		get_tree().change_scene_to_file(SETUP_SCENE))
	_big("⏻   Oyundan çık", func() -> void: get_tree().quit())


func _row(caption: String, tip: String = "") -> HBoxContainer:
	var h: HBoxContainer = HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	h.tooltip_text = tip
	_card.add_child(h)
	var l: Label = UIKit.label(h, caption, 15)
	l.custom_minimum_size.x = 150
	return h


func _slider(caption: String, key: String) -> void:
	var h: HBoxContainer = _row(caption)
	var s: HSlider = HSlider.new()
	s.min_value = 0.0
	s.max_value = 1.0
	s.step = 0.05
	s.value = float(Settings.get_value(key))
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(s)
	var v: Label = UIKit.label(h, "%d%%" % roundi(s.value * 100.0), 14, UITheme.TEXT_DIM)
	v.custom_minimum_size.x = 44
	s.value_changed.connect(func(x: float) -> void:
		v.text = "%d%%" % roundi(x * 100.0)
		Settings.set_value(key, x))


func _toggle(caption: String, key: String, tip: String = "") -> void:
	var h: HBoxContainer = _row(caption, tip)
	var c: CheckButton = CheckButton.new()
	c.button_pressed = bool(Settings.get_value(key))
	c.text = "Açık" if c.button_pressed else "Kapalı"
	c.toggled.connect(func(on: bool) -> void:
		c.text = "Açık" if on else "Kapalı"
		Settings.set_value(key, on))
	h.add_child(c)


func _choice(caption: String, key: String, labels: Array, values: Array) -> void:
	var h: HBoxContainer = _row(caption)
	var cur: float = float(Settings.get_value(key))
	var idx: int = 0
	for i: int in values.size():
		if absf(float(values[i]) - cur) < 0.01:
			idx = i
	var seg: HBoxContainer = UIKit.segmented(h, labels, idx, func(i: int) -> void: Settings.set_value(key, values[i]))
	seg.size_flags_horizontal = Control.SIZE_EXPAND_FILL


func _section(text: String) -> void:
	var l: Label = UIKit.label(_card, text.to_upper(), 12, UITheme.ACCENT.lightened(0.3))
	l.custom_minimum_size.y = 22


func _settings_page() -> void:
	_title("Ayarlar", "Değişiklikler hemen uygulanır ve kaydedilir.", "u_settings")
	_section("Ses")
	_slider("Müzik", "music")
	_slider("Efektler", "sfx")
	_section("Ekran")
	_toggle("Tam ekran", "fullscreen")
	_choice("Arayüz boyutu", "ui_scale", ["%85", "%100", "%115", "%130"], [0.85, 1.0, 1.15, 1.3])
	_section("Harita")
	_toggle("Gece-gündüz", "day_cycle", "Gün batımı, gece ışıkları (N tuşu)")
	_toggle("Bulutlar", "clouds", "Uzak bakışta bulutlar ve gölgeleri")
	_choice("Kamera hızı", "pan_speed", ["Yavaş", "Normal", "Hızlı"], [0.6, 1.0, 1.6])
	_section("Oyun")
	_toggle("Otomatik kayıt", "autosave", "Her Ocak ayında otomatik kayıt")
	_card.add_child(HSeparator.new())
	_big("←   Geri", func() -> void: _show("main"))


func _keys_page() -> void:
	_title("Kısayollar", "Klavye ve fare", "u_settings")
	var g: GridContainer = UIKit.grid(_card, 2, 6)
	for k: Array in KEYS:
		var pc: PanelContainer = PanelContainer.new()
		pc.add_theme_stylebox_override("panel", UITheme.box(Color("1d2738"), 5, Color("3a4c6a"), 1, 8, 2))
		pc.custom_minimum_size.x = 120
		g.add_child(pc)
		var kl: Label = UIKit.label(pc, String(k[0]), 13, UITheme.GOLD)
		kl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		UIKit.label(g, String(k[1]), 14)
	_card.add_child(HSeparator.new())
	_big("←   Geri", func() -> void: _show("main"))


func _unhandled_key_input(event: InputEvent) -> void:
	if visible and event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		close()
		get_viewport().set_input_as_handled()
