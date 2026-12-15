extends Node
## Her şehir için 4 ana kaynağı (Gıda, Sanayi, Altın, Bilim) yöneten ve
## saniyelik üretimi hesaplayan sistem. Zaman, GameManager hızına bağlıdır.

signal resources_changed

const RESOURCES: Array[String] = ["food", "industry", "gold", "science"]
const RESOURCE_NAMES: Dictionary = {
	"food": "Gıda", "industry": "Sanayi", "gold": "Altın", "science": "Bilim",
}
## Kaynağı etkileyen ideoloji çarpanı anahtarları (hepsi çarpılır).
const RESOURCE_MODIFIER_KEYS: Dictionary = {
	"food": ["agriculture"],
	"industry": ["industry"],
	"gold": ["trade", "trade_income"],
	"science": ["science"],
}
const EMIT_INTERVAL: float = 0.2

## city_id -> { base: Dictionary, stock: Dictionary, ideology: String, is_player: bool }
var _cities: Dictionary = {}
var _emit_timer: float = 0.0


func _process(delta: float) -> void:
	if GameManager.paused or _cities.is_empty():
		return
	var game_seconds: float = delta * GameManager.speed
	for city_id: int in _cities:
		var rates: Dictionary = get_city_rates(city_id)
		var stock: Dictionary = _cities[city_id]["stock"]
		for res: String in RESOURCES:
			stock[res] += rates[res] * game_seconds
	_emit_timer += delta
	if _emit_timer >= EMIT_INTERVAL:
		_emit_timer = 0.0
		resources_changed.emit()


func reset() -> void:
	_cities.clear()


func register_city(city_id: int, base_production: Dictionary, ideology_id: String, is_player: bool) -> void:
	var stock: Dictionary = {}
	for res: String in RESOURCES:
		stock[res] = 0.0
	_cities[city_id] = {
		"base": base_production.duplicate(),
		"stock": stock,
		"ideology": ideology_id,
		"is_player": is_player,
	}


## Şehrin saniyelik net üretimini döndürür (ideoloji + zorluk çarpanlarıyla).
func get_city_rates(city_id: int) -> Dictionary:
	var rates: Dictionary = {}
	if not _cities.has(city_id):
		return rates
	var data: Dictionary = _cities[city_id]
	var ai_mult: float = 1.0 if data["is_player"] else GameManager.get_ai_bonus()
	for res: String in RESOURCES:
		var mult: float = ai_mult
		for key: String in RESOURCE_MODIFIER_KEYS[res]:
			mult *= GameManager.get_ideology_modifier(data["ideology"], key)
		rates[res] = float(data["base"].get(res, 0.0)) * mult
	return rates


func get_city_stock(city_id: int) -> Dictionary:
	return _cities[city_id]["stock"] if _cities.has(city_id) else {}


## Oyuncuya ait tüm şehirlerin toplam stoğu.
func get_player_totals() -> Dictionary:
	var totals: Dictionary = {}
	for res: String in RESOURCES:
		totals[res] = 0.0
	for city_id: int in _cities:
		if _cities[city_id]["is_player"]:
			for res: String in RESOURCES:
				totals[res] += _cities[city_id]["stock"][res]
	return totals


func get_player_rates() -> Dictionary:
	var totals: Dictionary = {}
	for res: String in RESOURCES:
		totals[res] = 0.0
	for city_id: int in _cities:
		if _cities[city_id]["is_player"]:
			var rates: Dictionary = get_city_rates(city_id)
			for res: String in RESOURCES:
				totals[res] += rates[res]
	return totals
