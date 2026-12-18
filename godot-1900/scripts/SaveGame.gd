class_name SaveGame
extends RefCounted
## Kayıt / yükleme: tüm yöneticilerin durumu tek dosyada (FileAccess.store_var; Vector2,
## Color ve tamsayı anahtarlar korunur). Yükleme WorldMap'i yeniden kurar, sonra durumu yazar.

const SLOTS: Dictionary = { "quick": "user://save_quick.sav", "auto": "user://save_auto.sav" }
const VERSION: int = 1
const WORLD_MAP_SCENE: String = "res://scenes/main/WorldMap.tscn"

## Yönetici → kaydedilen özellikler.
const STATE: Dictionary = {
	"EconomyManager": ["cities", "tax_levels"],
	"TechManager": ["researched", "queue"],
	"EventManager": ["active", "_fired"],
	"DiplomacyManager": ["factions", "wars", "alliances", "routes", "relations"],
	"MilitaryManager": ["armies", "mobilization", "exhaustion", "_next_id", "templates"],
	"GeneralManager": ["generals", "_next_id"],
	"BorderManager": ["forts", "builds", "fronts", "tension"],
	"NavalManager": ["fleets", "blockaded", "supremacy", "raid_loss"],
	"AirManager": ["wings", "superiority", "cas_power", "_next_id"],
	"FinanceManager": ["policy", "policy_month", "debt", "prices"],
	"AIController": ["_peace_offer", "_alliance_offer"],
	"CityPlanner": ["plans"],
}


static func exists(slot: String = "quick") -> bool:
	return FileAccess.file_exists(SLOTS[slot])


## Kayıt dosyasının kısa özeti (menüde göstermek için).
static func describe(slot: String = "quick") -> String:
	var d: Dictionary = _read(slot)
	if d.is_empty():
		return ""
	var g: Dictionary = d["game"]
	var months: int = int(g["months"])
	return "%s %d • %s" % [GameManager.MONTH_NAMES[months % 12], int(GameManager.START_YEAR) + months / 12,
		String(GameManager.get_ideology(g["ideology"]).get("name", g["ideology"]))]


static func save(map: Node, slot: String = "quick") -> String:
	if GameManager.ended:
		return "Oyun bitti; kaydedilemez."
	var data: Dictionary = {
		"version": VERSION,
		"game": {
			"year": GameManager.game_year, "months": GameManager.total_months(),
			"last_month": GameManager._last_month_index, "difficulty": int(GameManager.difficulty),
			"ideology": GameManager.player_ideology_id,
		},
		"city_of_map": map.get("_city_of_map"),
		"state": {},
	}
	for mgr: String in STATE:
		var node: Node = map.get_tree().root.get_node(mgr)
		var st: Dictionary = {}
		for prop: String in STATE[mgr]:
			st[prop] = node.get(prop)
		data["state"][mgr] = st
	var f: FileAccess = FileAccess.open(SLOTS[slot], FileAccess.WRITE)
	if f == null:
		return "Kayıt dosyası yazılamadı."
	f.store_var(data)
	f.close()
	return ""


static func _read(slot: String) -> Dictionary:
	if not exists(slot):
		return {}
	var f: FileAccess = FileAccess.open(SLOTS[slot], FileAccess.READ)
	if f == null:
		return {}
	var v: Variant = f.get_var()
	f.close()
	if not (v is Dictionary) or int(v.get("version", 0)) != VERSION:
		return {}
	return v


## Kaydı açar: oyunu başlatır ve WorldMap'e geçer; WorldMap durumu apply() ile yükler.
static func load_game(tree: SceneTree, slot: String = "quick") -> String:
	var d: Dictionary = _read(slot)
	if d.is_empty():
		return "Kayıt bulunamadı veya eski sürüm."
	var g: Dictionary = d["game"]
	GameManager.start_new_game(String(g["ideology"]), int(g["difficulty"]) as GameManager.Difficulty)
	GameManager.pending_load = d
	GameManager.show_tutorial = false
	tree.change_scene_to_file(WORLD_MAP_SCENE)
	return ""


## WorldMap kurulduktan sonra çağrılır: yöneticilerin durumunu kayıttakiyle değiştirir.
static func apply(tree: SceneTree, d: Dictionary) -> void:
	var g: Dictionary = d["game"]
	GameManager.game_year = float(g["year"])
	GameManager._last_month_index = int(g["last_month"])
	for mgr: String in d["state"]:
		var node: Node = tree.root.get_node_or_null(mgr)
		if node == null:
			continue
		var st: Dictionary = d["state"][mgr]
		for prop: String in st:
			var cur: Variant = node.get(prop)
			if cur is Array:
				(cur as Array).assign(st[prop])   # tipli diziler (Array[String] vb.)
			else:
				node.set(prop, st[prop])
	SupplyManager.refresh()
	EconomyManager.invalidate()
