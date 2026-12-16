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
	_decorate()
	for id: String in GameManager.ideologies:
		_ideology_ids.append(id)
		_ideology_option.add_item(GameManager.ideologies[id]["name"])
	for d: int in GameManager.DIFFICULTY_INFO:
		_difficulty_option.add_item(GameManager.DIFFICULTY_INFO[d]["name"], d)
	_difficulty_option.select(GameManager.Difficulty.NORMAL)

	_ideology_option.item_selected.connect(_on_ideology_selected)
	_difficulty_option.item_selected.connect(_on_difficulty_selected)
	_start_button.pressed.connect(_on_start_pressed)
	_add_tutorial_option()
	_add_load_buttons()

	_on_ideology_selected(0)
	_on_difficulty_selected(GameManager.Difficulty.NORMAL)

	# Açılışta yumuşak fade-in.
	_panel.modulate.a = 0.0
	create_tween().tween_property(_panel, "modulate:a", 1.0, 0.5)


func _on_ideology_selected(index: int) -> void:
	var data: Dictionary = GameManager.get_ideology(_ideology_ids[index])
	var lines: Array[String] = [data["description"]]
	for key: String in data["modifiers"]:
		var pct: int = roundi((float(data["modifiers"][key]) - 1.0) * 100.0)
		lines.append("%s%d%% %s" % ["+" if pct >= 0 else "", pct, MODIFIER_LABELS.get(key, key)])
	_ideology_desc.text = "\n".join(lines)


func _on_difficulty_selected(index: int) -> void:
	var d: int = _difficulty_option.get_item_id(index)
	_difficulty_desc.text = GameManager.DIFFICULTY_INFO[d]["description"]


var _tutorial_check: CheckBox


func _add_tutorial_option() -> void:
	var box: Node = _start_button.get_parent()
	_tutorial_check = CheckBox.new()
	_tutorial_check.text = "Öğreticiyi göster (adım adım anlatım)"
	var cfg: ConfigFile = ConfigFile.new()
	cfg.load(SETTINGS)
	_tutorial_check.button_pressed = not bool(cfg.get_value("game", "tutorial_done", false))
	box.add_child(_tutorial_check)
	box.move_child(_tutorial_check, _start_button.get_index())


func _on_start_pressed() -> void:
	GameManager.show_tutorial = _tutorial_check.button_pressed
	if _tutorial_check.button_pressed:
		var cfg: ConfigFile = ConfigFile.new()
		cfg.load(SETTINGS)
		cfg.set_value("game", "tutorial_done", true)   # sonraki oyunlarda varsayılan kapalı
		cfg.save(SETTINGS)
	var ideology_id: String = _ideology_ids[_ideology_option.selected]
	var difficulty: int = _difficulty_option.get_selected_id()
	GameManager.start_new_game(ideology_id, difficulty as GameManager.Difficulty)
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
