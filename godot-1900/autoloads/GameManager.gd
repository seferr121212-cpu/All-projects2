extends Node
## Oyun saati, hız, zorluk ve oyuncu ideolojisini tutan global yönetici.
## Zaman: 1900.0'dan başlar, 1x hızda saniyede 1 ay ilerler.

signal date_changed(year: float)
signal month_passed(year: int, month: int)
signal speed_changed(speed: int)
signal paused_changed(paused: bool)

enum Difficulty { EASY, NORMAL, HARD, NIGHTMARE }

const START_YEAR: float = 1900.0
const END_YEAR: float = 2026.0
const MONTHS_PER_SECOND: float = 1.0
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
var paused: bool = false
var speed: int = 1
var difficulty: Difficulty = Difficulty.NORMAL
var player_ideology_id: String = "democracy"
var ideologies: Dictionary = {}
var tech_tree: Dictionary = {}

var _last_month_index: int = 0


func _ready() -> void:
	ideologies = _load_json("res://data/ideologies.json")
	tech_tree = _load_json("res://data/tech_tree.json")


func _process(delta: float) -> void:
	if paused:
		return
	var prev_month: int = _last_month_index
	game_year += delta * speed * MONTHS_PER_SECOND / 12.0
	if game_year >= END_YEAR:
		game_year = END_YEAR
	date_changed.emit(game_year)
	var month_index: int = total_months()
	if month_index != prev_month:
		_last_month_index = month_index
		month_passed.emit(get_year(), get_month())


func start_new_game(ideology_id: String, new_difficulty: Difficulty) -> void:
	player_ideology_id = ideology_id
	difficulty = new_difficulty
	game_year = START_YEAR
	paused = false
	speed = 1
	_last_month_index = total_months()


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
