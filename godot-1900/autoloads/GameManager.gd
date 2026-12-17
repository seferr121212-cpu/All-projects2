extends Node
## Oyun saati, hız, zorluk, oyuncu ideolojisi, veri dosyaları ve bildirimler.
## Zaman: 1900.0'dan başlar, 1x hızda saniyede 1 ay ilerler.

signal date_changed(year: float)
signal month_passed(year: int, month: int)
signal speed_changed(speed: int)
signal paused_changed(paused: bool)
signal notification(text: String, level: String)
signal game_ended(won: bool, title: String, text: String)

enum Difficulty { EASY, NORMAL, HARD, NIGHTMARE }

const PLAYER_ID: int = 0
const CITY_COUNT: int = 10
const START_YEAR: float = 1900.0
const END_YEAR: float = 2026.0
const SPEEDS: Array[int] = [1, 2, 4]
const MONTH_NAMES: Array[String] = [
	"Ocak", "Şubat", "Mart", "Nisan", "Mayıs", "Haziran",
	"Temmuz", "Ağustos", "Eylül", "Ekim", "Kasım", "Aralık",
]
const DIFFICULTY_INFO: Dictionary = {
	Difficulty.EASY: { "name": "Kolay", "ai_bonus": 0.8, "description": "Yapay zeka %20 daha az üretir." },
	Difficulty.NORMAL: { "name": "Normal", "ai_bonus": 1.0, "description": "Dengeli, adil bir rekabet." },
	Difficulty.HARD: { "name": "Zor", "ai_bonus": 1.25, "description": "Yapay zeka %25 daha fazla üretir." },
	Difficulty.NIGHTMARE: { "name": "Kabus", "ai_bonus": 1.5, "description": "Yapay zeka %50 daha fazla üretir." },
}

var game_year: float = START_YEAR
var months_per_second: float = 1.0
var paused: bool = false
var ended: bool = false
var speed: int = 1
var difficulty: Difficulty = Difficulty.NORMAL
var player_ideology_id: String = "democracy"
var ideologies: Dictionary = {}
var tech_tree: Dictionary = {}
var buildings: Dictionary = {}
var units: Dictionary = {}
var ships: Dictionary = {}
var aircraft: Dictionary = {}
var events: Array = []
var pending_load: Dictionary = {}
var show_tutorial: bool = false     # yeni oyunda öğretici açılsın mı   # SaveGame.load_game → WorldMap

var _last_month_index: int = 0


func _ready() -> void:
	ideologies = _load_json("res://data/ideologies.json")
	tech_tree = _load_json("res://data/tech_tree.json")
	buildings = _load_json("res://data/buildings.json")
	units = _load_json("res://data/units.json")
	ships = _load_json("res://data/ships.json")
	aircraft = _load_json("res://data/aircraft.json")
	events = _load_json("res://data/events.json").get("events", [])


func _process(delta: float) -> void:
	if paused or ended:
		return
	game_year = minf(game_year + delta * speed * months_per_second / 12.0, END_YEAR)
	date_changed.emit(game_year)
	var target: int = total_months()
	while _last_month_index < target and not ended:
		_last_month_index += 1
		month_passed.emit(int(START_YEAR) + floori(_last_month_index / 12.0), _last_month_index % 12)


func start_new_game(ideology_id: String, new_difficulty: Difficulty) -> void:
	player_ideology_id = ideology_id
	difficulty = new_difficulty
	game_year = START_YEAR
	paused = false
	ended = false
	speed = 1
	_last_month_index = 0
	pending_load = {}


## Oyun içi geçen süre (ay cinsinden). Duraklatılmışsa 0.
func game_delta(delta: float) -> float:
	return 0.0 if paused or ended else delta * speed * months_per_second


func total_months() -> int:
	return int(floor((game_year - START_YEAR) * 12.0 + 0.0001))


func get_year() -> int:
	return int(START_YEAR) + floori(total_months() / 12.0)


func get_month() -> int:
	return total_months() % 12


func get_date_string() -> String:
	return "%s %d" % [MONTH_NAMES[get_month()], get_year()]


func set_paused(value: bool) -> void:
	if paused == value:
		return
	paused = value
	paused_changed.emit(paused)


func set_speed(value: int) -> void:
	if not SPEEDS.has(value):
		return
	speed = value
	set_paused(false)
	speed_changed.emit(speed)


func notify(text: String, level: String = "info") -> void:
	notification.emit(text, level)


func end_game(won: bool, title: String, text: String) -> void:
	if ended:
		return
	ended = true
	game_ended.emit(won, title, text)


func get_ideology(id: String) -> Dictionary:
	return ideologies.get(id, {})


func get_ideology_modifier(id: String, key: String) -> float:
	return float(get_ideology(id).get("modifiers", {}).get(key, 1.0))


func get_ai_bonus() -> float:
	return float(DIFFICULTY_INFO[difficulty]["ai_bonus"])


func _load_json(path: String) -> Dictionary:
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error("JSON açılamadı: %s" % path)
		return {}
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if parsed is Dictionary:
		return parsed
	push_error("JSON geçersiz: %s" % path)
	return {}
