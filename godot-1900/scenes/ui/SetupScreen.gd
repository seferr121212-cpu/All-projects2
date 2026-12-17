extends Control
## Oyun başlangıç ekranı: ideoloji + zorluk seçimi.

const WORLD_MAP_SCENE: String = "res://scenes/main/WorldMap.tscn"
const SETTINGS: String = "user://settings.cfg"
const MODIFIER_LABELS: Dictionary = {
	"trade": "Ticaret", "science": "Bilim", "war_stability": "Savaş İstikrarı",
	"military_production": "Askeri Üretim", "construction": "İnşaat", "diplomacy": "Diplomasi",
	"agriculture": "Tarım", "industry": "Sanayi", "trade_income": "Ticaret Geliri",
	"unit_cost": "Birim Maliyeti",
}

@onready var _ideology_option: OptionButton = %IdeologyOption
@onready var _ideology_desc: Label = %IdeologyDesc
@onready var _difficulty_option: OptionButton = %DifficultyOption
@onready var _difficulty_desc: Label = %DifficultyDesc
@onready var _start_button: Button = %StartButton
@onready var _panel: PanelContainer = %Panel

var _ideology_ids: Array[String] = []


func _ready() -> void:
	Settings.apply_all()
	_decorate()
	for id: String in GameManager.ideologies:
		_ideology_ids.append(id)
	%Panel.get_parent().visible = false   # eski tek sütunlu form yerine yeni düzen
	_build_layout()
	_select_ideology(0)
	_select_difficulty(GameManager.Difficulty.NORMAL)


var _ideo: int = 0
var _diff: int = GameManager.Difficulty.NORMAL
var _ideo_cards: Array[Button] = []
var _diff_desc: Label
var _tutorial_check: CheckBox
var _left: VBoxContainer
var _right: PanelContainer


func _build_layout() -> void:
	var root: HBoxContainer = HBoxContainer.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.offset_left = 56.0
	root.offset_right = -40.0
	root.offset_top = 30.0
	root.offset_bottom = -26.0
	root.add_theme_constant_override("separation", 40)
	add_child(root)
	# Sol: başlık, tanıtım, kayıtlar
	_left = VBoxContainer.new()
	_left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_left.alignment = BoxContainer.ALIGNMENT_CENTER
	_left.add_theme_constant_override("separation", 10)
	root.add_child(_left)
	var t: Label = UIKit.label(_left, "Yüzyılın\nDevletleri", 58, UITheme.GOLD)
	t.add_theme_constant_override("outline_size", 10)
	t.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6))
	t.add_theme_constant_override("line_spacing", -12)
	var sub: Label = UIKit.label(_left, "1900 – 2026  •  10 şehir devleti, tek bir yüzyıl", 18, Color("cbd5e1"))
	sub.add_theme_constant_override("outline_size", 6)
	sub.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6))
	var feats: VBoxContainer = VBoxContainer.new()
	feats.add_theme_constant_override("separation", 6)
	_left.add_child(feats)
	for f: Array in [["unit_tank", "Ordular, donanma ve sınır tahkimatları"], ["r_gold", "Ekonomi, ticaret rotaları ve krediler"],
			["r_science", "Buhar gücünden füzyona teknoloji"], ["n_globe", "İttifaklar, casusluk ve dört zafer yolu"], ["u_stats", "Şehrini yol yol, bina bina planla"]]:
		var h: HBoxContainer = HBoxContainer.new()
		h.add_theme_constant_override("separation", 10)
		feats.add_child(h)
		UIKit.icon(h, String(f[0]), 30)
		var fl: Label = UIKit.label(h, String(f[1]), 15, Color("e2e8f0"))
		fl.add_theme_constant_override("outline_size", 5)
		fl.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.55))
	var gap: Control = Control.new()
	gap.custom_minimum_size.y = 14
	_left.add_child(gap)
	for slot: String in ["quick", "auto"]:
		if not SaveGame.exists(slot):
			continue
		var info: String = SaveGame.describe(slot)
		if info == "":
			continue
		var b: Button = Button.new()
		b.text = ("▶  Hızlı kayda devam et\n" if slot == "quick" else "▶  Otomatik kayda devam et\n") + info
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size = Vector2(380, 54)
		b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		b.add_theme_font_size_override("font_size", 14)
		b.add_theme_stylebox_override("normal", UITheme.box(Color(0.06, 0.08, 0.12, 0.88), 10, Color("3a4c6a"), 1, 14, 6))
		b.add_theme_stylebox_override("hover", UITheme.box(Color(0.1, 0.14, 0.22, 0.95), 10, UITheme.GOLD.darkened(0.2), 1, 14, 6))
		b.pressed.connect(func() -> void: SaveGame.load_game(get_tree(), slot))
		_left.add_child(b)
	# Sağ: yeni oyun kartı
	_right = PanelContainer.new()
	var st: StyleBoxFlat = UITheme.box(Color(0.05, 0.07, 0.1, 0.94), 16, Color("33445f"), 1, 22, 18)
	st.border_width_top = 3
	st.border_color = UITheme.GOLD.darkened(0.25)
	st.shadow_color = Color(0, 0, 0, 0.55)
	st.shadow_size = 24
	_right.add_theme_stylebox_override("panel", st)
	_right.custom_minimum_size.x = 600
	_right.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	root.add_child(_right)
	var v: VBoxContainer = VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	_right.add_child(v)
	UIKit.label(v, "YENİ OYUN", 13, UITheme.GOLD.darkened(0.1))
	UIKit.label(v, "Yönetim biçimini seç", 22, Color("f1f5f9"))
	var grid: GridContainer = UIKit.grid(v, 2, 8)
	for i: int in _ideology_ids.size():
		_ideo_cards.append(_ideology_card(grid, i))
	UIKit.label(v, "Zorluk", 16, Color("f1f5f9"))
	var names: Array = []
	for d: int in GameManager.DIFFICULTY_INFO:
		names.append(GameManager.DIFFICULTY_INFO[d]["name"])
	UIKit.segmented(v, names, _diff, func(i: int) -> void: _select_difficulty(i))
	_diff_desc = UIKit.label(v, "", 13, UITheme.TEXT_DIM)
	_tutorial_check = CheckBox.new()
	_tutorial_check.text = "Öğreticiyi göster (adım adım anlatım)"
	var cfg: ConfigFile = ConfigFile.new()
	cfg.load(SETTINGS)
	_tutorial_check.button_pressed = not bool(cfg.get_value("game", "tutorial_done", false))
	v.add_child(_tutorial_check)
	var start: Button = Button.new()
	start.text = "Oyuna Başla  ▶"
	start.custom_minimum_size.y = 54
	start.add_theme_font_size_override("font_size", 21)
	start.add_theme_stylebox_override("normal", UITheme.box(Color("2563eb"), 10, Color("60a5fa"), 1))
	start.add_theme_stylebox_override("hover", UITheme.box(Color("3b82f6"), 10, Color("93c5fd"), 1))
	start.add_theme_stylebox_override("pressed", UITheme.box(Color("1d4ed8"), 10, Color("60a5fa"), 1))
	start.pressed.connect(_on_start_pressed)
	v.add_child(start)
	for n: Control in [_left, _right]:
		n.modulate.a = 0.0
		create_tween().tween_property(n, "modulate:a", 1.0, 0.6)


func _ideology_card(parent: Node, i: int) -> Button:
	var id: String = _ideology_ids[i]
	var data: Dictionary = GameManager.get_ideology(id)
	var b: Button = Button.new()
	b.toggle_mode = true
	b.custom_minimum_size = Vector2(272, 116)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.add_theme_stylebox_override("normal", UITheme.box(Color("131b29"), 10, Color("2c3a50"), 1, 8, 6))
	b.add_theme_stylebox_override("hover", UITheme.box(Color("1a2438"), 10, Color("4a5f84"), 1, 8, 6))
	var sel: StyleBoxFlat = UITheme.box(Color("1b2c4c"), 10, UITheme.GOLD, 2, 8, 6)
	b.add_theme_stylebox_override("pressed", sel)
	b.add_theme_stylebox_override("hover_pressed", sel)
	b.tooltip_text = String(data["description"])
	b.pressed.connect(func() -> void: _select_ideology(i))
	parent.add_child(b)
	var m: MarginContainer = MarginContainer.new()
	m.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side: String in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + side, 8)
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(m)
	var h: HBoxContainer = HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.add_child(h)
	UIKit.icon(h, "u_" + id, 70)
	var v: VBoxContainer = VBoxContainer.new()
	v.add_theme_constant_override("separation", 3)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(v)
	UIKit.label(v, String(data["name"]), 18, Color.WHITE).mouse_filter = Control.MOUSE_FILTER_IGNORE
	var chips: HFlowContainer = HFlowContainer.new()
	chips.add_theme_constant_override("h_separation", 4)
	chips.add_theme_constant_override("v_separation", 3)
	chips.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(chips)
	for key: String in data["modifiers"]:
		var pct: int = roundi((float(data["modifiers"][key]) - 1.0) * 100.0)
		var good: bool = pct >= 0 if key != "unit_cost" else pct <= 0
		var c: PanelContainer = UIKit.chip(chips, "%s%d%% %s" % ["+" if pct >= 0 else "", pct, MODIFIER_LABELS.get(key, key)], UIKit.GOOD if good else UIKit.BAD)
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return b


func _select_ideology(i: int) -> void:
	_ideo = i
	for k: int in _ideo_cards.size():
		_ideo_cards[k].button_pressed = k == i


func _select_difficulty(i: int) -> void:
	_diff = i
	if _diff_desc:
		_diff_desc.text = GameManager.DIFFICULTY_INFO[i]["description"]


func _on_start_pressed() -> void:
	GameManager.show_tutorial = _tutorial_check.button_pressed
	if _tutorial_check.button_pressed:
		var cfg: ConfigFile = ConfigFile.new()
		cfg.load(SETTINGS)
		cfg.set_value("game", "tutorial_done", true)   # sonraki oyunlarda varsayılan kapalı
		cfg.save(SETTINGS)
	GameManager.start_new_game(_ideology_ids[_ideo], _diff as GameManager.Difficulty)
	get_tree().change_scene_to_file(WORLD_MAP_SCENE)


func _decorate() -> void:
	var bg: ColorRect = $Background
	bg.visible = false
	var grad: Gradient = Gradient.new()
	grad.set_color(0, Color("0b1018"))
	grad.set_color(1, Color("1c2a40"))
	var tex: GradientTexture2D = GradientTexture2D.new()
	tex.gradient = grad
	tex.fill_from = Vector2(0.5, 0.0)
	tex.fill_to = Vector2(0.5, 1.0)
	var rect: TextureRect = TextureRect.new()
	rect.texture = tex
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(rect)
	move_child(rect, 0)
	if ResourceLoader.exists("res://assets/map/world_0_0.jpg"):
		_add_map_backdrop()
		_style_title()
		return
	# Arka planda soluk izometrik elmas deseni
	var pattern: Control = Control.new()
	pattern.set_anchors_preset(Control.PRESET_FULL_RECT)
	pattern.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pattern.draw.connect(func() -> void:
		var size_v: Vector2 = pattern.size
		for gx: int in range(0, int(size_v.x / 90.0) + 2):
			for gy: int in range(0, int(size_v.y / 45.0) + 2):
				var c: Vector2 = Vector2(gx * 90.0 + (45.0 if gy % 2 == 1 else 0.0), gy * 45.0)
				pattern.draw_polyline(PackedVector2Array([c + Vector2(0, -22), c + Vector2(45, 0), c + Vector2(0, 22), c + Vector2(-45, 0), c + Vector2(0, -22)]), Color(1, 1, 1, 0.035), 1.0))
	add_child(pattern)
	move_child(pattern, 1)
	_style_title()


## Açılış ekranı: Blender'da render edilen dünya haritası, yavaşça kayan ve kararan bir fon olarak.
func _add_map_backdrop() -> void:
	var holder: Control = Control.new()
	holder.set_anchors_preset(Control.PRESET_FULL_RECT)
	holder.clip_contents = true
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(holder)
	move_child(holder, 1)
	var map: TextureRect = TextureRect.new()
	map.texture = load("res://assets/map/world_0_0.jpg")
	map.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	map.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	map.set_anchors_preset(Control.PRESET_FULL_RECT)
	map.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(map)
	map.ready.connect(func() -> void:
		map.pivot_offset = map.size * 0.5
		map.scale = Vector2(1.35, 1.35)
		var tw: Tween = map.create_tween().set_loops().set_trans(Tween.TRANS_SINE)
		tw.tween_property(map, "position", Vector2(-120, -50), 40.0)
		tw.tween_property(map, "position", Vector2(120, 50), 40.0))
	var shade: Gradient = Gradient.new()
	shade.set_color(0, Color(0.03, 0.05, 0.08, 0.35))
	shade.set_color(1, Color(0.03, 0.05, 0.08, 0.85))
	var st: GradientTexture2D = GradientTexture2D.new()
	st.gradient = shade
	st.fill = GradientTexture2D.FILL_RADIAL
	st.fill_from = Vector2(0.5, 0.5)
	st.fill_to = Vector2(1.1, 0.5)
	var veil: TextureRect = TextureRect.new()
	veil.texture = st
	veil.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(veil)
	move_child(veil, 2)


## Kayıtlı oyunlar için "Devam et" düğmeleri (başla düğmesinin altına).
func _add_load_buttons() -> void:
	var box: Node = _start_button.get_parent()
	for slot: String in ["quick", "auto"]:
		if not SaveGame.exists(slot):
			continue
		var info: String = SaveGame.describe(slot)
		if info == "":
			continue
		var b: Button = Button.new()
		b.text = ("Hızlı kayda devam et  —  " if slot == "quick" else "Otomatik kayda devam et  —  ") + info
		b.custom_minimum_size.y = 40
		b.pressed.connect(func() -> void: SaveGame.load_game(get_tree(), slot))
		box.add_child(b)
		box.move_child(b, _start_button.get_index() + 1)


func _style_title() -> void:
	var title: Label = %Panel.get_node("Margin/VBox/Title")
	title.add_theme_font_size_override("font_size", 40)
	title.add_theme_color_override("font_color", UITheme.GOLD)
	var start: Button = _start_button
	start.add_theme_stylebox_override("normal", UITheme.box(Color("2563eb"), 9, Color("60a5fa"), 1))
	start.add_theme_stylebox_override("hover", UITheme.box(Color("3b82f6"), 9, Color("93c5fd"), 1))
	start.add_theme_stylebox_override("pressed", UITheme.box(Color("1d4ed8"), 9, Color("60a5fa"), 1))
