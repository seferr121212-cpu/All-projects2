extends Control
## Oyun başlangıç ekranı: ideoloji + zorluk seçimi.

const WORLD_MAP_SCENE: String = "res://scenes/main/WorldMap.tscn"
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


func _on_start_pressed() -> void:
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
	var title: Label = %Panel.get_node("Margin/VBox/Title")
	title.add_theme_font_size_override("font_size", 40)
	title.add_theme_color_override("font_color", UITheme.GOLD)
	var start: Button = _start_button
	start.add_theme_stylebox_override("normal", UITheme.box(Color("2563eb"), 9, Color("60a5fa"), 1))
	start.add_theme_stylebox_override("hover", UITheme.box(Color("3b82f6"), 9, Color("93c5fd"), 1))
	start.add_theme_stylebox_override("pressed", UITheme.box(Color("1d4ed8"), 9, Color("60a5fa"), 1))
