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
